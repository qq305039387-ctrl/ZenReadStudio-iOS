import Foundation

struct AIInsightResult {
    let explanation: String
    let usage: String
    let memoryHook: String
}

enum AIService {
    static func analyze(paragraph: String, apiKey: String) async -> AIInsightResult {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedKey.isEmpty {
            return localFallback(paragraph: paragraph)
        }

        let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(trimmedKey)"
        guard let url = URL(string: endpoint) else {
            return localFallback(paragraph: paragraph)
        }

        let prompt = """
        请对以下书籍段落做精读拆解，严格按三行输出（不要多余符号）：
        解释：<用通俗大白话解释核心观点>
        用法：<给出1个工作或生活中的具体落地用法>
        联想：<给出1个生动形象的记忆联想钩子>

        原文：\(paragraph)
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let text = parts.first?["text"] as? String {
                return parseStructured(text: text, fallbackText: paragraph)
            }
        } catch {
            return localFallback(paragraph: paragraph)
        }

        return localFallback(paragraph: paragraph)
    }

    private static func parseStructured(text: String, fallbackText: String) -> AIInsightResult {
        var exp = ""
        var use = ""
        var hook = ""
        for line in text.components(separatedBy: .newlines) {
            if line.contains("解释：") || line.contains("解释:") {
                exp = line.replacingOccurrences(of: "解释：", with: "").replacingOccurrences(of: "解释:", with: "").trimmingCharacters(in: .whitespaces)
            } else if line.contains("用法：") || line.contains("用法:") {
                use = line.replacingOccurrences(of: "用法：", with: "").replacingOccurrences(of: "用法:", with: "").trimmingCharacters(in: .whitespaces)
            } else if line.contains("联想：") || line.contains("联想:") {
                hook = line.replacingOccurrences(of: "联想：", with: "").replacingOccurrences(of: "联想:", with: "").trimmingCharacters(in: .whitespaces)
            }
        }
        if exp.isEmpty { return localFallback(paragraph: fallbackText) }
        return AIInsightResult(
            explanation: exp,
            usage: use.isEmpty ? "将其拆解为今天的一个小行动并在复盘时验证。" : use,
            memoryHook: hook.isEmpty ? "将该观点与你最熟悉的一个生活场景绑定记忆。" : hook
        )
    }

    private static func localFallback(paragraph: String) -> AIInsightResult {
        let preview = String(paragraph.prefix(36))
        return AIInsightResult(
            explanation: "本段核心围绕「\(preview)...」展开，强调先理解底层逻辑再付诸行动。（在设置中填入 Gemini API Key 可解锁云端深度拆解）",
            usage: "读完本段后，花 30 秒在脑中用自己的话复述一遍，并写下一个明天就能用上的具体场景。",
            memoryHook: "把这段话当成给明天自己发的一条关键备忘录，绑定到固定动作上触发回忆。"
        )
    }
}
