import Foundation

/// A semantic edit is data for inspection until the host answers for this exact request.
struct Proposal {
    let draft: String
    let reason: String

    private enum Intent {
        case conflict, speed, appearance, writing, code, general, restricted
    }

    // Keep quoted examples and fenced code out of the local ambiguity detector.
    // The original prompt is never modified by this scan.
    private static func visibleProse(_ source: String) -> String {
        var lines = [Substring]()
        var fence: Character?
        for line in source.split(whereSeparator: { $0.isNewline }) {
            let s = line.drop(while: { $0.isWhitespace })
            if s.hasPrefix("```") || s.hasPrefix("~~~") {
                if fence == nil { fence = s.first } else if fence == s.first { fence = nil }
                continue
            }
            if fence == nil && !s.hasPrefix(">") { lines.append(s) }
        }
        let joined = lines.joined(separator: "\n")
        return joined.replacingOccurrences(
            of: #"`[^`\n]*`|“[^“”]*”|「[^「」]*」|"[^"]*""#,
            with: " ", options: .regularExpression
        ).lowercased()
    }

    static func suggest(for prompt: String) -> Proposal? {
        let text = visibleProse(prompt).trimmingCharacters(in: .whitespacesAndNewlines)
        func matches(_ pattern: String) -> Bool {
            text.range(of: pattern, options: .regularExpression) != nil
        }
        guard !text.isEmpty else { return nil }
        let conflict =
            (matches(#"(?:必须|务必|一定要)联网"#) && matches(#"(?:禁止|不得|不要|不能)联网"#))
            || (matches(#"\bmust (?:be online|connect to the internet)\b"#)
                && matches(#"\b(?:offline only|must stay offline|never connect to the internet)\b"#))
        // A concrete instruction like “处理下列文件” is not “处理下”.
        // Look for common open-ended requests. Codex can send other cases as draft + reason.
        let vague =
            matches(#"(?:优化|改进|处理|调整|完善|搞|弄|改|修|美化|整理|提升|润色|做|写|改好)(?:一下|下(?!列|述|面|方|一|载|次)|一改|一弄|一搞)"#)
            || matches(
                #"(?:好看|漂亮|美观|专业|高级|顺畅|流畅|快|好用|简洁|酷|好)(?:一?点|一些|些)|(?:更好|更快|更美观|更专业|更流畅|更好用|更高级)(?:[了点些吧\s，。！？,.!?]|$)"#
            )
            || matches(
                #"看着办|随便(?:做|写|改|弄|搞)|按你(?:的想法|觉得)|你来决定|(?:这个|那个|这|它)(?:该|要)?怎么(?:弄|办|改|搞)|(?:做|来|写|搞|开发|弄|设计)(?:一?个)(?:好看|漂亮|高级|有意思|好用|实用|完美|厉害)的|^(?:这个|那个|这样|它|就这个)[。？！!?]*$"#
            )
            || matches(
                #"\b(?:make|do) [a-z ]{1,48} (?:better|nicer?|cool|faster|good|prettier|great|more professional|cleaner)\b"#
            )
            || matches(
                #"\b(?:fix|improve|optimi[sz]e|polish|rework|clean up|sort out|handle|help me with) (?:it|this|that)\b|\b(?:clean|fix|sort) (?:this|it|that) (?:up|out)\b|\bas you see fit\b"#
            )
        let short =
            text.utf8.count < 140
            && (matches(
                #"^(?:我想|我要|我希望|请|把|帮忙|给我|给|帮|能不能|可以|能否|要不){0,4}(?:(?:优化|完善|改进|美化|调整|润色|改改|处理|修改|修复|弄个|搞个|搞定|解决|看看)(?!下[列述面方一载次])[^，。！？,!?\n]{0,16}|.{0,22}(?:优化|改改|美化|处理|弄弄|改进|搞定|有问题|不太对|不对劲|看看))\s*[。！？!?.]*$"#
            )
                || matches(
                    #"^(?:please )?(?:(?:improve|optimi[sz]e|fix|polish|enhance|clean up|rework|handle|help with) (?:the |my |our )?[\w -]{1,32}|(?:this|it|that) (?:is broken|doesn.t work|looks wrong))[.!?]*$"#
                ))
        guard conflict || vague || short else { return nil }
        // A file size, word limit or separate concrete task doesn't explain “better”.
        let additional = matches(#"另外|顺便|同时|还要|此外|[。！？]\s*\S|\b(?:also|in addition)\b"#)
        if !conflict && !additional
            && (matches(#"(?:改为|改成|调整为|替换为|缩短到|降低到|设置为|控制在)\s*\S+"#)
                || matches(#"\b(?:by replacing|by changing|from \S+ to \S+|to (?:under|below|at most) \d+)\b"#))
        {
            return nil
        }
        // Prefer a conservative proposal to contradicting an explicit editing restriction.
        let protected =
            matches(
                #"(?:别|不要|禁止|保持|保留|请勿|不得|不能|不许|不可|不准|不改|无需|严禁|仅能|只能|只改).{0,18}(?:字号|大小|字体|标题|间距|排版|布局|界面|层级|功能|视觉|样式|逻辑|接口|结构|顺序|语气|重复|ui)"#
            )
            || matches(
                #"(?:字号|大小|字体|标题|间距|排版|布局|界面|层级|视觉|样式|逻辑|接口|结构|顺序|语气|ui).{0,10}(?:不变|不动|不改|保持|保留|固定|不能|不要|禁止)"#)
            || matches(
                #"\b(?:do not|must not|don't|don’t|never|avoid|preserve|keep|without|only)\b.{0,55}\b(?:layout|spacing|fonts?|headings?|typography|style|ui|structure|logic|interfaces?|tone|order)\b"#
            )
        let kind: Intent
        if conflict {
            kind = .conflict
        } else if protected {
            kind = .restricted
        } else if matches(#"快|性能|卡顿|流畅|\b(?:speed|faster|performance|slow)\b"#) {
            kind = .speed
        } else if matches(
            #"界面|页面|网页|首页|网站|布局|视觉|美观|好看|漂亮|\b(?:ui|ux|page|layout|site|website|webpage|dashboard|design|prettier)\b"#
        ) {
            kind = .appearance
        } else if matches(#"文章|文案|文字|这段话|邮件|段落|写作|润色|\b(?:copy|email|text|paragraph|writing|essay|article)\b"#)
        {
            kind = .writing
        } else if matches(#"代码|函数|程序|脚本|\b(?:code|script|function)\b"#) {
            kind = .code
        } else {
            kind = .general
        }
        return compose(kind, prompt: prompt, language: .detect(text))
    }

    private static func compose(_ intent: Intent, prompt: String, language tr: AppLanguage) -> Proposal {
        let reason: String
        let suggestion: String
        switch intent {
        case .conflict:
            reason = tr(
                "The network requirements conflict. The draft leaves that decision open.",
                "联网要求互相冲突。建议先确认哪条要求优先。")
            suggestion = tr(
                "Before making changes, ask which network requirement takes priority.",
                "执行前先确认应当联网还是保持离线，确认前暂停涉及网络的操作。")
        case .restricted:
            reason = tr(
                "Some changes are off limits. I suggest checking the scope before choosing an improvement.",
                "原文限定了可改动的范围。建议先确认范围内有哪些改进空间。")
            suggestion = tr(
                "Respect the stated limits. Identify one issue within the allowed scope, propose a change and describe how to verify it.",
                "遵守原文限制，在允许改动的范围内找出一个具体问题，提出改进方案并说明如何验证。")
        case .speed:
            reason = tr(
                "The performance target is unclear. I suggest comparing the same operation before and after.",
                "原文没有明确提速标准。建议用同一操作的前后耗时来验证。")
            suggestion = tr(
                "Measure the slow operation, address its main bottleneck and compare timings on the same input without changing the result.",
                "先测量耗时，定位并改善最慢的环节。用相同输入对比优化前后的耗时，核对结果是否一致。")
        case .appearance:
            reason = tr(
                "The design goal is open. I suggest focusing on readability and keeping existing functionality.",
                "原文没有明确优化方向。建议先改善可读性，保留现有功能。")
            suggestion = tr(
                "Preserve existing functionality. Adjust heading hierarchy, font sizes and spacing so readers can quickly find the main content.",
                "保留现有功能，调整标题层级、字号和间距，让用户能快速找到主要内容。")
        case .writing:
            reason = tr(
                "The editing goal is open. I suggest focusing on clarity while preserving meaning.",
                "原文没有明确改写标准。建议保留原意，优先提升清晰度。")
            suggestion = tr(
                "Lead with the main point and remove repetition. Keep the facts, tone and qualifications intact.",
                "突出主旨，合并重复表达，保留事实、语气和限定条件。")
        case .code:
            reason = tr(
                "The scope is open. I suggest a small, behavior-preserving change.",
                "代码改动范围不明确。建议先改善可读性，保持现有行为。")
            suggestion = tr(
                "Simplify redundant logic, keep public interfaces and behavior unchanged, and check the affected cases.",
                "简化重复逻辑，保持对外接口和行为不变，验证受影响的用例。")
        case .general:
            reason = tr(
                "The intended outcome is unclear. I suggest starting with a concrete proposal.",
                "原文没有说清要达到的效果。建议先明确目标，再给出具体方案。")
            suggestion = tr(
                "Identify the target and desired outcome. Ask about missing essentials, then propose one concrete change and a way to check it.",
                "明确处理对象和预期效果。如缺少关键信息，先询问，再提出一项具体改进和验证方法。")
        }
        // Replace a generic first clause only when we can account for its whole subject.
        // Otherwise preserve the exact text, including any limits or exceptions, above the proposal.
        if intent == .appearance {
            let cn =
                #"^(?:请|把|将|给|帮忙|帮我|请把)?(?:优化一下|优化下|优化|改进一下|美化一下)?((?:这[个张]|我的|我们的|该|当前的?)?(?:网页|网站|首页|界面|页面|布局))(?:优化一下|优化下|优化|改进一下|美化一下|弄得?好看一?点|改得?好看一?点)?[吧吗]?[，。！、,.! ]*(?=\n|$|不要|禁止|不能|保留|支持|不得|必须)"#
            let en =
                #"(?i)^(?:improve|optimise|optimize|polish|make) ((?:the |my |this |our )?(?:web ?page|site|website|dashboard|layout|ui))(?: (?:look )?(?:better|nicer|prettier))?[.!]?(?=\s*(?:$|\n|do not|never|keep|preserve|without))"#
            let pattern = tr(en, cn)
            if let re = try? NSRegularExpression(pattern: pattern),
                let match = re.firstMatch(in: prompt, range: NSRange(prompt.startIndex..., in: prompt)),
                let subject = Range(match.range(at: 1), in: prompt), let clause = Range(match.range, in: prompt)
            {
                let goal = tr("Make \(prompt[subject]) easier to read.", "提升\(prompt[subject])的可读性。")
                return Proposal(
                    draft: goal + tr(" ", "") + suggestion + prompt[clause.upperBound...], reason: reason)
            }
        }
        return Proposal(draft: prompt + "\n" + suggestion, reason: reason)
    }
}

struct Review {
    let proposal: Proposal
    let language: AppLanguage
    // Exactly the response extract_keywords produced from the original. No draft terms.
    let originalKeywords: Object
    let callID: Any
    let requestID = "prism-review-" + UUID().uuidString

    private var yes: String { language("Approve this draft", "同意，采用这版提示词") }
    private var no: String { language("Decline and extract original keywords", "不同意，只提取原文关键词") }

    private var message: String {
        [
            language("Proposed change", "改动说明"), proposal.reason, "",
            language("Draft for review", "待确认的优化稿"), proposal.draft, "",
            language(
                "Use this exact draft? Declining returns only keywords from the original. This does not run the task.",
                "是否采用这版提示词？不同意时只提取原文关键词。确认仅用于选定提示词，不会执行任务。"),
        ].joined(separator: "\n")
    }

    var request: Object {
        let choice: Object = ["type": "string", "title": language("Your decision", "请选择"), "enum": [no, yes]]
        let schema: Object = ["type": "object", "properties": ["decision": choice], "required": ["decision"]]
        return [
            "jsonrpc": "2.0", "id": requestID, "method": "elicitation/create",
            "params": ["message": message, "requestedSchema": schema] as Object,
        ]
    }

    private func output(_ status: String, _ text: String, extra: Object = [:]) -> Object {
        var data = extra
        data["status"] = status
        data["language"] = language("en", "zh")
        return ["isError": false, "structuredContent": data, "content": [["type": "text", "text": text]]]
    }

    var preview: Object {
        output(
            "pending_review", message, extra: ["preview": ["draft": proposal.draft, "reason": proposal.reason]])
    }
    var cancelled: Object {
        output("cancelled", language("No draft was adopted.", "未采用优化稿。"))
    }
    private var declined: Object {
        var result = originalKeywords
        var data = result["structuredContent"] as? Object ?? [:]
        data["status"] = "declined"
        result["structuredContent"] = data
        return result
    }

    func resolve(_ response: Object) -> Object {
        guard response["error"] == nil, let answer = response["result"] as? Object,
            let action = answer["action"] as? String
        else { return preview }
        switch action {
        case "cancel": return cancelled
        case "decline": return declined
        case "accept":
            guard let content = answer["content"] as? Object, content.count == 1,
                let decision = content["decision"] as? String
            else { return preview }
            if decision == no { return declined }
            guard decision == yes else { return preview }
            var data = originalKeywords["structuredContent"] as? Object ?? [:]
            data["prompt"] = proposal.draft
            let words = (data["keywords"] as? [String] ?? []).joined(separator: language(", ", "、"))
            let prefix = words.isEmpty ? "" : language("Keywords", "关键词") + "\n" + words + "\n\n"
            return output(
                "approved", prefix + language("Approved prompt", "已确认提示词") + "\n" + proposal.draft, extra: data)
        default: return preview
        }
    }
}
