import Foundation
import NaturalLanguage

struct Refinement: Equatable {
    var prompt = ""
    var words: [String] = []
    var repetitions = 0
    var fillers = 0
    struct Change: Equatable {
        let duplicate: Bool
        let text: String
        func label(_ lang:AppLanguage) -> String {
            let reason = duplicate ? lang("Duplicate", "重复内容") : lang("Filler", "客套语")
            return reason + "   " + text
        }
    }
    var changes: [Change] = []
    var removed: Int { repetitions + fillers }
    mutating func record(_ s: String, duplicate: Bool) {
        if duplicate { repetitions += 1 } else { fillers += 1 }
        if changes.count < 80 {
            changes.append(Change(duplicate:duplicate, text:String(s.prefix(180)) + (s.count > 180 ? "…" : "")))
        }
    }
}

enum Refiner {
    private static let intro = try! NSRegularExpression(pattern:
        #"(?i)^(?:(?:你好呀?|您好|哈[喽啰]|大家好|嗯+|呃+|那个|就是说|怎么说呢|再次强调一下|再强调一下|我再说一遍|辛苦了|谢谢(?:你|啦|大家)?|非常感谢(?:你)?|多谢|拜托了)[，,、：:\s]+|(?:我就是想请你帮我|我这边想请你帮我|我想请你帮我|我想请你|我想让你帮我|我希望你能帮我|我希望你可以帮我|我想要你帮我|能不能请你帮我|能不能帮我|可不可以帮我|可以帮我|请你帮我|麻烦你帮我|麻烦帮我|请帮我|麻烦你|帮我|请你们|请你)[，,\s]*|(?:hi|hello|thanks|thank you),\s*|(?:could you please|would you please|please help me|please)\s+)"#)
    private static let greeting: Set<String> = ["你好","您好","你好呀","大家好","多谢","谢谢啦","非常感谢","非常感谢你","谢谢","谢谢你","辛苦了","拜托了","嗯","呃","hi","hello","thanks","thank you","thanks a lot"]
    private static let ordered = try! NSRegularExpression(pattern:
        #"(?i)^(?:\d+[.)、]|[一二三四五六七八九十]+、|[-*+>#•]|首先|然后|再(?!强调)|接着|最后|重复|依次|如果|否则|除非|当|若|先|then\b|next\b|repeat\b|if\b|else\b|finally\b)"#)
    private static let endMarks = CharacterSet(charactersIn: "。！？.!?，,；;")
    private static let whitespace = CharacterSet.whitespacesAndNewlines

    // Never split across a comma: the condition and the action belong together.
    private static func sentences(_ line: String) -> [String] {
        if line.contains(where: { "`'‘’“”\"《》「」()（）[]{}<>".contains($0) }) || line.contains("://") { return [line] }
        var start = line.startIndex, result = [String]()
        for i in line.indices {
            let next = line.index(after: i)
            if "。！？".contains(line[i]) || (".!?".contains(line[i]) && (next == line.endIndex || line[next].isWhitespace)) {
                if next < line.endIndex && "。！？.!?".contains(line[next]) { continue }
                result.append(String(line[start..<next]))
                start = next
            }
        }
        if start < line.endIndex { result.append(String(line[start...])) }
        return result
    }
    static func run(_ input: String, limit: Int = 10, cancelled: () -> Bool = { false }) -> Refinement {
        var result = Refinement(), output = [String](), prose = [String]()
        var fence: String?
        var previous: String?
        // Preserve multi-line literals and treat code and lists as boundaries for deduplication.
        var quote: Character?
        let pairs: [Character: Character] = ["“":"”","「":"」","『":"』","\"":"\"","‘":"’"]
        for raw in input.split(omittingEmptySubsequences:false, whereSeparator: { $0.isNewline }) {
            if cancelled() { return Refinement() }
            let line = String(raw)
            let clean = line.trimmingCharacters(in: whitespace)
            if let marker = fence {
                output.append(line)
                if clean.hasPrefix(marker), clean.allSatisfy({ $0 == marker.first }) { fence = nil }
                continue
            }
            if quote == nil, clean.hasPrefix("```") || clean.hasPrefix("~~~") {
                fence = String(clean.prefix(while: { $0 == clean.first }))
                previous = nil
                output.append(line)
                continue
            }
            if clean.isEmpty {
                if quote != nil { output.append(line) }
                else if let last = output.last, !last.isEmpty { output.append("") }
                continue
            }
            let wasQuoted = quote != nil
            if !line.hasPrefix("    ") && !line.hasPrefix("\t") {
                for c in line {
                    if let close = quote {
                        if c == close { quote = nil }
                    } else { quote = pairs[c] }
                }
            }
            let listed = ordered.firstMatch(in:clean, range:NSRange(clean.startIndex...,in:clean)) != nil
            if wasQuoted || quote != nil || listed || line.hasPrefix(" ") || line.hasPrefix("\t") ||
                "{[|$`".contains(clean.first!) || clean.contains("://") || clean.contains("`") || clean.contains("=") {
                previous = nil
                output.append(line)
                if !line.hasPrefix("    ") && !line.hasPrefix("\t") { prose.append(clean) }
                continue
            }
            var joined = ""
            for part in sentences(clean) {
                let item = part.trimmingCharacters(in: whitespace)
                guard !item.isEmpty else { continue }
                let bare = item.trimmingCharacters(in:endMarks).trimmingCharacters(in:whitespace)
                if greeting.contains(bare.lowercased()) {
                    result.record(item,duplicate:false)
                    continue
                }
                var text = item
                // Bound repeated prefix stripping for unusually repetitive single lines.
                var stripped = 0
                while stripped < 12, let m = intro.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)),
                   let r = Range(m.range,in:text) {
                    let rest = String(text[r.upperBound...])
                    if !rest.trimmingCharacters(in:endMarks).isEmpty && !rest.hasPrefix("的") {
                        result.record(String(text[r]),duplicate:false)
                        stripped += 1
                        text = rest
                    } else { break }
                }
                let canDedup = ordered.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)) == nil
                    && !text.contains(where: { "“”\"「」".contains($0) })
                if canDedup && previous == text {
                    result.record(text,duplicate:true)
                    continue
                }
                previous = canDedup ? text : nil
                if !joined.isEmpty, part.first?.isWhitespace == true { joined += " " }
                joined += text
            }
            if !joined.isEmpty { output.append(joined); prose.append(joined) }
        }
        if output.last == "" && fence == nil && quote == nil { output.removeLast() }
        result.prompt = output.joined(separator:"\n")
        if result.prompt.isEmpty && !input.trimmingCharacters(in:whitespace).isEmpty {
            result = Refinement(prompt:input)
        }
        result.words = Keywords.extract(prose, limit:limit, cancelled:cancelled)
        return result
    }
}

private enum Keywords {
    static let ignore = Set("""
    我们 你们 他们 自己 一个 一些 可以 可能 需要 希望 这样 那样 那些 这些 这个 那个 如果 然后 而且 必须 不要 禁止 一定 不能 没有 可以的话 时候 以及 使用 实现 任务 就是 进行 要求 内容 东西 十分 非常 太过 更加 相关 做到 上面 下面 这里 关于 最后 帮助 感谢 麻烦 请问 谢谢 你好 还是 还有 再次 最好 真的 所有 一下 尽量 比较 怎么 什么 只是 确保 必须要 提供 包括 同时 每个 帮我 请你 让它 是否 支持 不超过 至少 开发 一个 工具 项目 输入 输出 注意 结果 之后 分别 验证 冗杂 冗长 重复 非常好 简单 希望能 做好 每张 每份 只要 只能 要做 任务 应用 可以帮助
    a an and after as at are be before but by can could create do does don don't for from give have help hello hi how i if in into is it its just like make me my must need no not of on only or our please should that the their then these this to use using want we when where which with without would you your thanks thank also provide build write will any some more than never add so all each here less very much really keep include ensure process well get let done being been any app following possible required them you during until
    """.split(whereSeparator: { $0.isWhitespace }).map(String.init))
    // Match the qualifier together with its target. A keyword like "upload" alone
    // misrepresents "do not upload". Bounds also take priority over single words.
    static let quantity = #"(?<!\d)\d++(?:\.\d++)?(?:[ \t]*(?:[KMGT]B|ms|fps|(?:milliseconds?|seconds?|minutes?|hours?|days?|pages?|words?|characters?|tokens?|secs?|mins?|hrs?)\b|分钟|小时|秒|天|毫秒|页|字|%|％))"#
    static let qualifiers = #"(?:不超过|不低于|不少于|不得超过|小于等于|大于等于|最多|最少|至少|至多|大于|小于|低于|高于|≤|≥|>=|<=|<|>|at most|at least|no more than|no less than|up to|under|less than|more than|within)[ \t]*"#
    static let negativeZH = #"(?:禁止|严禁|不得|不要|不能|不可|无需|不允许|请勿|不支持|不(?:上传|覆盖|发送|联网|修改|删除|保存|安装|使用|写入|下载|调用|包含|依赖|收集|共享|执行))[^，。；：、！？,;:!?.\n\r]{0,18}(?=[，。；：、！？,;:!?.\n\r]|$)"#
    static let negativeEN = #"\b(?:do not|does not|don't|don’t|must not|should not|never|no|without|cannot|avoid)\s+(?!(?:more|less)\s+than\b)[a-z0-9_+#-]+(?:[ \t]+(?!(?:and|or|but|if|unless|then|when|so|except|with|while)\b)[a-z0-9_+#-]+){0,3}"#
    static let terms = #"Apple Silicon|Intel Macs?\b|test reports?\b|image compression|unit tests?\b|command line|source code|Visual Studio Code|Mac OS X|Node\.js|M\s*系列|(?:macOS|Python|Swift|iOS|Android|Java|Ubuntu|Xcode|Windows|Linux|Go|React|Vue|Ruby|Rust|Node|PHP|Chrome|Safari|TypeScript|PostgreSQL|MySQL)[ \t]+v?\d+(?:\.\d+)*\+?|[A-Za-z][A-Za-z0-9_]*(?:[.\-][a-z0-9_]+)*(?:\+\+|#)?|保留原图|保留原件|原文件|关键词|提示词|关键字|菜单栏|重命名|批量导入|原始文件|测试报告|图片压缩|兼容性|增长率|用户体验|用户界面|人工智能|机器学习|数据库|命令行|文件夹|数据分析|数据可视化|可视化|中文|英文|中英文|源代码|单元测试|深色模式|本地运行|离线运行|苹果芯片|芯片|精简|提炼"#
    static let special = try! NSRegularExpression(pattern:
        "(?i)(" + qualifiers + quantity + "|" + negativeZH + "|" + negativeEN + ")|" + quantity + "|" + terms)
    struct Entry { var word: String; var bonus: Int; var count: Int; let index: Int }
    static func extract(_ lines: [String], limit:Int, cancelled: () -> Bool) -> [String] {
        var dict = [String:Entry]()
        let tokenizer = NLTokenizer(unit:.word)
        func add(_ word: String, _ weight: Int) {
            let key = word.lowercased()
            guard word.count >= 2, word.count <= 44, !ignore.contains(key),
                  !word.allSatisfy({ $0.isNumber }) else { return }
            if dict[key] != nil { dict[key]?.count += 1 }
            else { dict[key] = Entry(word:word,bonus:weight,count:1,index:dict.count) }
        }
        func tokenize(_ fragment: Substring) {
            guard fragment.unicodeScalars.contains(where: { $0.value > 0x2E7F }) else { return }
            let text = String(fragment)
            tokenizer.string = text
            tokenizer.enumerateTokens(in:text.startIndex..<text.endIndex) { range, _ in
                let word = String(text[range])
                add(word, word.count > 2 ? 4 : 2)
                return true
            }
        }
        for line in lines {
            if cancelled() { return [] }
            var start = line.startIndex
            special.enumerateMatches(in:line,range:NSRange(start...,in:line)) { m,_,_ in
                guard let m, let range = Range(m.range,in:line) else {return}
                tokenize(line[start..<range.lowerBound])
                let word = String(line[range]).trimmingCharacters(in:.whitespaces)
                let isTech = word.dropFirst().contains(where: { $0.isUppercase || $0.isNumber || $0 == "." || $0 == "+" })
                    || word.first?.isNumber == true || word.contains(" ") || ["Intel","Swift","Codex","Python","Java","Linux","Windows","Rust","Docker"].contains(word)
                let weight = m.range(at:1).location != NSNotFound ? 12 : (isTech ? 7 : (word.first?.isASCII == true ? 3 : 6))
                add(word,weight)
                start = range.upperBound
            }
            tokenize(line[start...])
        }
        func score(_ e: Entry) -> Int { e.bonus + min(6,(e.count-1)*3) }
        return dict.values.sorted {
            let a = score($0), b = score($1)
            return a == b ? $0.index < $1.index : a > b
        }.prefix(max(1,min(10,limit))).sorted { $0.index < $1.index }.map(\.word)
    }
}
