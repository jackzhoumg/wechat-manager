import Foundation

enum ShellError: LocalizedError {
    case failed(String, Int32, String)

    var errorDescription: String? {
        switch self {
        case let .failed(cmd, code, output):
            return "\(cmd) 失败（\(code)）：\(output.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
    }
}

/// 同步执行命令行工具。参数直接传给进程，不经过 shell，避免转义问题。
@discardableResult
func run(_ tool: String, _ args: [String], stdin: String? = nil) throws -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: tool)
    p.arguments = args
    let out = Pipe()
    p.standardOutput = out
    p.standardError = out
    if let stdin {
        let inPipe = Pipe()
        p.standardInput = inPipe
        try p.run()
        inPipe.fileHandleForWriting.write(Data(stdin.utf8))
        try inPipe.fileHandleForWriting.close()
    } else {
        try p.run()
    }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    let text = String(decoding: data, as: UTF8.self)
    guard p.terminationStatus == 0 else {
        throw ShellError.failed((tool as NSString).lastPathComponent, p.terminationStatus, text)
    }
    return text
}
