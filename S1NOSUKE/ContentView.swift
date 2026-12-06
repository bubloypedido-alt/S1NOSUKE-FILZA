
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var importing = false
    @State private var files: [URL] = []
    @State private var message = ""

    var body: some View {
        NavigationView {
            VStack {
                Button {
                    importing = true
                } label: {
                    Label("Importar archivos",
                          systemImage: "folder.badge.plus")
                        .padding()
                }

                Text(message)
                    .font(.caption)

                List(files, id: \.self) { file in
                    Label(file.lastPathComponent,
                          systemImage: "doc")
                }
            }
            .navigationTitle("S1NOSUKE FILZA")
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                do {
                    let urls = try result.get()
                    let manager = FileManager.default
                    let folder = manager.urls(
                        for: .documentDirectory,
                        in: .userDomainMask
                    )[0]

                    for url in urls {
                        let access = url.startAccessingSecurityScopedResource()
                        defer {
                            if access {
                                url.stopAccessingSecurityScopedResource()
                            }
                        }

                        let destination = folder
                            .appendingPathComponent(UUID().uuidString)

                        try manager.createDirectory(
                            at: destination,
                            withIntermediateDirectories: true
                        )

                        let file = destination
                            .appendingPathComponent(url.lastPathComponent)

                        try manager.copyItem(
                            at: url,
                            to: file
                        )

                        files.append(file)
                    }

                    message = "Archivos importados correctamente"
                } catch {
                    message = error.localizedDescription
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
