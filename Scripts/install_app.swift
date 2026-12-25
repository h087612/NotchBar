#!/usr/bin/env swift
import Foundation
import Darwin

// Used by make app and make install. Stage on the destination volume, then swap whole bundles.
let files = FileManager.default
func stop(_ message: String) throws -> Never {
    throw NSError(domain: "NotchBar", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
}

func install() throws {
    guard CommandLine.arguments.count == 3 else { try stop("Expected the source app and destination directory") }
    let source = URL(fileURLWithPath: CommandLine.arguments[1])
    let root = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    let target = root.appendingPathComponent("NotchBar.app")
    try files.createDirectory(at: root, withIntermediateDirectories: true)
    let scratch = root.appendingPathComponent(".NotchBar-" + UUID().uuidString)
    try files.createDirectory(at: scratch, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: scratch) }
    let staged = scratch.appendingPathComponent("NotchBar.app")
    try files.copyItem(at: source, to: staged)
    let expectedBundleID = ProcessInfo.processInfo.environment["BUNDLE_ID"] ?? "com.local.NotchBar"
    guard Bundle(url: staged)?.bundleIdentifier == expectedBundleID,
          files.isExecutableFile(atPath: staged.appendingPathComponent("Contents/MacOS/NotchBar").path)
    else { try stop("Invalid NotchBar bundle") }
    let verify = Process()
    verify.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
    verify.arguments = ["--verify", "--strict", staged.path]
    try verify.run()
    verify.waitUntilExit()
    guard verify.terminationStatus == 0 else { try stop("Signature verification failed") }

    let exists = files.fileExists(atPath: target.path)
    if exists {
        let attributes = try target.resourceValues(forKeys: [.isSymbolicLinkKey])
        guard attributes.isSymbolicLink == false, Bundle(url: target)?.bundleIdentifier == expectedBundleID
        else { try stop("Refusing to replace an unrelated app or symlink at \(target.path)") }
    }
    guard renamex_np(staged.path, target.path, UInt32(exists ? RENAME_SWAP : RENAME_EXCL)) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
    print("Installed \(target.path)")
}

do {
    try install()
} catch {
    FileHandle.standardError.write(Data("Install failed: \(error.localizedDescription)\n".utf8))
    exit(1)
}
