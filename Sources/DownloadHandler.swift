import Foundation
import WebKit
import AppKit

// Implement WKDownloadDelegate and helpers in a separate file to keep App.swift focused on UI.

final class DownloadHandler: NSObject {
    static let shared = DownloadHandler()
    private override init() {}

    func presentSavePanel(suggestedFilename: String?, completion: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename ?? "Download"
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.allowsOtherFileTypes = true
        panel.begin { resp in
            completion(resp == .OK ? panel.url : nil)
        }
    }
}

@available(macOS 12.0, *)
final class DownloadDelegate: NSObject, WKDownloadDelegate {
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        DownloadHandler.shared.presentSavePanel(suggestedFilename: suggestedFilename) { url in
            completionHandler(url)
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        // Done. Optionally notify the user.
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        NSLog("Download failed: \(error.localizedDescription)")
    }
}

extension DownloadHandler {
    @available(macOS 12.0, *)
    static let delegate = DownloadDelegate()
}

