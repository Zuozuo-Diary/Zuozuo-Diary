import SwiftUI
import PDFKit
import UniformTypeIdentifiers
import CoreText
import ZuozuoCore

struct ExportURL: Identifiable { let id = UUID(); let url: URL }

@MainActor
enum ReportPDF {
    static func create(pet: Pet, data: DiaryData, summary: ReportSummary, month: Date, year: Date, costs: Bool, notes: Bool) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        var layoutError: Error?
        let bytes = renderer.pdfData { context in
            context.beginPage()
            let title = "\(pet.name) · 左左日记"
            title.draw(at: CGPoint(x: 36, y: 32), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22), .foregroundColor: UIColor(Theme.green)])
            "1AliceLiu · github.com/1AliceLiu/zuozuo-diary · 官方免费".draw(at: CGPoint(x: 36, y: 65), withAttributes: [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.secondaryLabel])
            drawChart(context: context, page: page, data: data, petID: pet.id, anchor: month, yearly: false, top: 108)
            drawChart(context: context, page: page, data: data, petID: pet.id, anchor: year, yearly: true, top: 410)
            let paragraph = NSMutableParagraphStyle(); paragraph.lineBreakMode = .byWordWrapping; paragraph.lineSpacing = 4
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.black, .paragraphStyle: paragraph]
            let text = NSAttributedString(string: ([title] + summary.lines(costs: costs, notes: notes)).joined(separator: "\n\n"), attributes: attributes)
            let framesetter = CTFramesetterCreateWithAttributedString(text)
            var offset = 0
            while offset < text.length {
                context.beginPage()
                let cg = context.cgContext
                cg.saveGState(); cg.textMatrix = .identity
                cg.translateBy(x: 0, y: page.height); cg.scaleBy(x: 1, y: -1)
                let path = CGPath(rect: CGRect(x: 36, y: 36, width: 523, height: 770), transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
                let visible = CTFrameGetVisibleStringRange(frame)
                guard visible.length > 0 else { cg.restoreGState(); layoutError = DiaryError("报告文字排版失败，请缩短备注后重试"); break }
                CTFrameDraw(frame, cg); cg.restoreGState()
                offset += visible.length
            }
        }
        if let layoutError { throw layoutError }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("左左日记-报告-\(UUID().uuidString.prefix(8)).pdf")
        try bytes.write(to: url, options: Data.WritingOptions.atomic)
        return url
    }
    private static func drawChart(context: UIGraphicsPDFRendererContext, page: CGRect, data: DiaryData, petID: String, anchor: Date, yearly: Bool, top: CGFloat) {
        let dateTitle = yearly ? String(DiaryDate.calendar.component(.year, from: anchor)) + " 年" : String(DiaryDate.day(anchor).prefix(7))
        (dateTitle + "体重变化").draw(at: CGPoint(x: 36, y: top), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 16), .foregroundColor: UIColor.black])
        let chart = WeightChart(entries: DiaryReports.weights(data: data, petID: petID, anchor: anchor, yearly: yearly), anchor: anchor, yearly: yearly)
            .padding(12).frame(width: 523, height: 225).background(.white).environment(\.colorScheme, .light).environment(\.locale, Locale(identifier: "zh_Hans_CN"))
        let image = ImageRenderer(content: chart); image.scale = 2
        image.uiImage?.draw(in: CGRect(x: 36, y: top + 30, width: 523, height: 225))
    }
}

struct ReportPreview: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var document: BinaryDocument?
    @State private var error: String?
    var body: some View {
        NavigationStack {
            PDFCanvas(url: url).navigationTitle("本期报告预览").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("下载", systemImage: "square.and.arrow.down") {
                        do { document = BinaryDocument(bytes: try Data(contentsOf: url), type: .pdf); exporting = true } catch { self.error = error.localizedDescription }
                    }.accessibilityIdentifier("download-report") }
                }
                .fileExporter(isPresented: $exporting, document: document, contentType: .pdf, defaultFilename: "左左日记-报告") { result in
                    if case .failure(let problem) = result { error = problem.localizedDescription }
                }
                .alert("保存报告", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("知道了", role: .cancel) {} } message: { Text(error ?? "") }
        }
    }
}

struct PDFCanvas: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView(); view.autoScales = true; view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url); view.accessibilityLabel = "PDF 报告预览"
        return view
    }
    func updateUIView(_ uiView: PDFView, context: Context) {}
}

struct BinaryDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.zip, .pdf]
    var bytes: Data
    var type: UTType
    init(bytes: Data, type: UTType) { self.bytes = bytes; self.type = type }
    init(configuration: ReadConfiguration) throws { bytes = configuration.file.regularFileContents ?? Data(); type = configuration.contentType }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}
