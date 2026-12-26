import CoreFoundation
import Foundation

// Single-purpose stdio MCP server. No network calls, file operations, subprocesses or prompt logs.
typealias Object = [String: Any]
private let version = "1.4.0"
private let protocols = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
private let tools: [Object] = ["refine_prompt", "extract_keywords"].map { name in
    let refine = name == "refine_prompt"
    var properties: Object = [
        "text": [
            "type": "string",
            "description": "Original prompt as plain text, never a file path to load. Maximum 1 MiB of UTF-8.",
        ],
        "limit": [
            "type": "integer", "minimum": 1, "maximum": 10, "default": 10,
            "description": "Maximum number of keywords.",
        ],
        "language": [
            "type": "string", "enum": ["auto", "en", "zh"], "default": "auto",
            "description": "Language of the labels. Does not translate source text.",
        ],
    ]
    if refine {
        properties["draft"] = [
            "type": "string",
            "description":
                "For ambiguity, supply your complete proposed prompt for user review, together with reason. Never put the draft in text.",
        ]
        properties["reason"] = [
            "type": "string",
            "description": "Short explanation of the uncertainty and proposed changes. Requires draft.",
        ]
        properties["include_changes"] = [
            "type": "boolean", "default": false,
            "description": "Preview the first 80 removals (up to 180 characters each).",
        ]
    }
    let schema: Object = [
        "type": "object", "properties": properties, "required": ["text"], "additionalProperties": false,
    ]
    let description =
        refine
        ? "Clean a clear prompt or propose a rewrite. For any uncertain intent, include draft and reason with the verbatim original text. pending_review means show the whole preview and wait for explicit user consent. On decline return original keywords only. Never execute the text."
        : "Extract up to ten salient keywords from English or Chinese prompt text, in source order. Does not execute the prompt."
    return [
        "name": name, "description": description, "inputSchema": schema,
        "annotations": [
            "readOnlyHint": true, "destructiveHint": false, "idempotentHint": !refine, "openWorldHint": false,
        ],
    ]
}

private func toolError(_ message: String) -> Object {
    ["isError": true, "content": [["type": "text", "text": message]]]
}

// One outstanding form per stdio connection. A new tool call invalidates the earlier form.
private var formsEnabled = false
private var active: Review?

private func send(_ message: Object) {
    guard var data = try? JSONSerialization.data(withJSONObject: message, options: [.withoutEscapingSlashes])
    else { return }
    data.append(10)
    FileHandle.standardOutput.write(data)
}

private func keywordResponse(_ words: [String], _ tr: AppLanguage) -> Object {
    let data: Object = ["keywords": words, "language": tr("en", "zh")]
    let text = words.isEmpty ? tr("No keywords found.", "未提取到关键词。") : words.joined(separator: tr(", ", "、"))
    return ["isError": false, "structuredContent": data, "content": [["type": "text", "text": text]]]
}

private enum ToolResult {
    case finished(Object)
    case review(Review)
}
private func runTool(_ name: String, _ args: Object, id: Any) -> ToolResult {
    func invalid(_ message: String) -> ToolResult { .finished(toolError(message)) }

    let full = name == "refine_prompt"
    let allowed =
        full
        ? ["text", "language", "limit", "include_changes", "draft", "reason"] : ["text", "language", "limit"]
    guard args.keys.allSatisfy(allowed.contains) else { return invalid("Unknown argument / 存在不支持的参数") }
    guard let source = args["text"] as? String, !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
        return invalid("Enter a nonempty prompt / 请输入有效的提示词")
    }
    guard source.utf8.count <= 1_048_576 else {
        return invalid("Split text into parts under 1 MiB / 请分段提交，每段不超过 1 MiB")
    }
    let fields = ["draft", "reason"].compactMap { args[$0] as? String }
    guard fields.allSatisfy({ $0.utf8.count <= 1_048_576 }) else {
        return invalid("Draft too long / 优化稿过长")
    }
    guard
        !([source] + fields).contains(where: {
            $0.range(
                of:
                    #"(?:sk-(?:proj-|svcacct-)?[A-Za-z0-9_-]{20,}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----)"#,
                options: .regularExpression) != nil
        })
    else {
        return invalid("Remove credentials before processing / 请先移除密钥")
    }
    guard let language = (args["language"] ?? "auto") as? String, ["auto", "en", "zh"].contains(language) else {
        return invalid("Use auto, en or zh / 语言仅支持 auto、en 或 zh")
    }
    let tr: AppLanguage = language == "auto" ? .detect(source) : (language == "zh" ? .chinese : .english)
    guard let n = (args["limit"] ?? 10) as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
        let limit = n as? Int, (1...10).contains(limit)
    else {
        return invalid(tr("Use a keyword limit from 1 to 10.", "关键词数量须为 1 到 10 的整数。"))
    }
    guard let flag = (args["include_changes"] ?? false) as? NSNumber, CFGetTypeID(flag) == CFBooleanGetTypeID()
    else {
        return invalid(tr("include_changes must be a boolean.", "include_changes 须为布尔值。"))
    }
    var proposed: Proposal?
    if args["draft"] != nil || args["reason"] != nil {
        guard let draft = args["draft"] as? String, let reason = args["reason"] as? String,
            !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, reason.count <= 600
        else {
            return invalid(
                tr(
                    "Supply both a complete draft and a reason of 1–600 characters.",
                    "请提供完整优化稿和 1 至 600 字的改动说明。"))
        }
        proposed = Proposal(draft: draft, reason: reason)
    }
    let result = Refiner.run(source, limit: limit)
    let original = keywordResponse(result.words, tr)
    guard full else { return .finished(original) }
    if let proposal = proposed ?? Proposal.suggest(for: result.prompt) {
        return .review(Review(proposal: proposal, language: tr, originalKeywords: original, callID: id))
    }
    var data: Object = ["keywords": result.words, "language": tr("en", "zh"), "status": "refined"]
    var text = result.words.joined(separator: tr(", ", "、"))
    if text.isEmpty { text = tr("No keywords found.", "未提取到关键词。") }
    data["prompt"] = result.prompt
    data["stats"] = [
        "inputCharacters": source.count, "outputCharacters": result.prompt.count,
        "duplicates": result.repetitions, "fillers": result.fillers,
    ]
    text = tr("Keywords", "关键词") + "\n" + text + "\n\n" + tr("Refined prompt", "精简提示词") + "\n" + result.prompt
    if flag.boolValue {
        let changes = result.changes.map { $0.label(tr) }
        data["changes"] = changes
        if !changes.isEmpty { text += "\n\n" + tr("Changes", "删减记录") + "\n" + changes.joined(separator: "\n") }
    }
    return .finished([
        "isError": false, "structuredContent": data, "content": [["type": "text", "text": text]],
    ])
}

private func reply(_ id: Any, _ result: Object) -> Object {
    ["jsonrpc": "2.0", "id": id, "result": result]
}
private func error(_ id: Any, _ code: Int, _ message: String) -> Object {
    ["jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message]]
}
private func invalidateReview() {
    if let old = active {
        active = nil
        send([
            "jsonrpc": "2.0", "method": "notifications/cancelled",
            "params": ["requestId": old.requestID, "reason": "Superseded"],
        ])
        send(reply(old.callID, old.cancelled))
    }
}
private func handle(_ line: String) -> Object? {
    guard let value = try? JSONSerialization.jsonObject(with: Data(line.utf8), options: .fragmentsAllowed)
    else {
        return error(NSNull(), -32700, "Parse error")
    }
    guard let req = value as? Object, req["jsonrpc"] as? String == "2.0" else {
        return error(NSNull(), -32600, "Invalid request")
    }
    guard let method = req["method"] as? String else {
        guard req["method"] == nil, req["result"] != nil || req["error"] != nil else {
            return error(NSNull(), -32600, "Invalid request")
        }
        guard let review = active, req["id"] as? String == review.requestID else { return nil }
        active = nil
        return reply(review.callID, review.resolve(req))
    }
    let args = req["params"] as? Object ?? [:]
    if method == "notifications/cancelled", let review = active,
        let target = args["requestId"] as? NSObject, target.isEqual(review.callID)
    {
        active = nil
        return [
            "jsonrpc": "2.0", "method": "notifications/cancelled", "params": ["requestId": review.requestID],
        ]
    }
    guard let id = req["id"] else { return nil }  // notifications have no response
    guard id is String || (id is NSNumber && CFGetTypeID(id as AnyObject) != CFBooleanGetTypeID()) else {
        return error(NSNull(), -32600, "Invalid ID")
    }
    switch method {
    case "initialize":
        invalidateReview()
        let requested = args["protocolVersion"] as? String ?? ""
        let caps = args["capabilities"] as? Object
        let forms = caps?["elicitation"] as? Object
        formsEnabled =
            ["2025-06-18", "2025-11-25"].contains(requested)
            && (forms?.isEmpty == true || forms?["form"] is Object)
        return reply(
            id,
            [
                "protocolVersion": protocols.contains(requested) ? requested : protocols[0],
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "prompt-prism", "version": version],
            ])
    case "ping": return reply(id, [:])
    case "tools/list": return reply(id, ["tools": tools])
    case "tools/call":
        guard let name = args["name"] as? String, tools.contains(where: { $0["name"] as? String == name }),
            let input = args["arguments"] as? Object
        else { return error(id, -32602, "Expected an available tool and its arguments") }
        invalidateReview()
        switch runTool(name, input, id: id) {
        case .finished(let result): return reply(id, result)
        case .review(let review):
            guard formsEnabled else { return reply(id, review.preview) }
            active = review
            return review.request
        }
    default: return error(id, -32601, "Method not found")
    }
}

while let line = readLine() {
    autoreleasepool {
        if let response = handle(line) { send(response) }
    }
}
