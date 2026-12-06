import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

struct ContentView: View {
    private let fm = FileManager.default

    @State private var folder = FileManager.default.urls(
        for: .documentDirectory,
        in: .userDomainMask
    )[0]

    @State private var files: [URL] = []
    @State private var search = ""
    @State private var importing = false
    @State private var openingFolder = false
    @State private var clipboard: URL?
    @State private var cutting = false
    @State private var selected: URL?
    @State private var newName = ""
    @State private var renaming = false
    @State private var creating = false
    @State private var deleting = false
    @State private var message = ""
    @State private var showMessage = false
    @State private var externalFolder: URL?
    @State private var sharing: URL?

    var root: URL {
        externalFolder ?? fm.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
    }

    var filtered: [URL] {
        files.filter {
            search.isEmpty ||
            $0.lastPathComponent.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 8) {
                HStack {
                    Button {
                        if folder != root {
                            folder = folder.deletingLastPathComponent()
                            reload()
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(folder == root)

                    Text(folder.path)
                        .font(.caption)
                        .lineLimit(2)

                    Spacer()

                    Button {
                        reload()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .padding()

                List(filtered, id: \.self) { file in
                    HStack {
                        Image(systemName:
                            isFolder(file) ? "folder.fill" :
                            file.pathExtension.lowercased() == "zip" ?
                            "archivebox.fill" : "doc.fill"
                        )
                        .foregroundColor(
                            isFolder(file) ? .orange : .blue
                        )

                        Button {
                            if isFolder(file) {
                                folder = file
                                reload()
                            } else {
                                selected = file
                                notify(file.lastPathComponent)
                            }
                        } label: {
                            Text(file.lastPathComponent)
                                .foregroundColor(.primary)
                        }

                        Spacer()

                        Menu {
                            Button("Copiar") {
                                clipboard = file
                                cutting = false
                                notify("Archivo copiado")
                            }

                            Button("Cortar") {
                                clipboard = file
                                cutting = true
                                notify("Archivo listo para mover")
                            }

                            Button("Renombrar") {
                                selected = file
                                newName = file.lastPathComponent
                                renaming = true
                            }

                            if file.pathExtension.lowercased() == "zip" {
                                Button("Extraer ZIP") {
                                    extract(file)
                                }
                            }

                            Button("Exportar") {
                                sharing = file
                            }

                            Button("Eliminar", role: .destructive) {
                                selected = file
                                deleting = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.title2)
                        }
                    }
                }
                .searchable(text: $search, prompt: "Buscar archivos")

                Divider()

                HStack {
                    tool("Importar", "square.and.arrow.down") {
                        importing = true
                    }

                    Spacer()

                    tool("Carpeta", "folder.badge.plus") {
                        newName = ""
                        creating = true
                    }

                    Spacer()

                    tool("Pegar", "doc.on.clipboard") {
                        paste()
                    }

                    Spacer()

                    tool("Ubicaciones", "folder") {
                        openingFolder = true
                    }
                }
                .padding()
            }
            .navigationTitle("S1NOSUKE FILZA")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Mis documentos") {
                            externalFolder?.stopAccessingSecurityScopedResource()
                            externalFolder = nil
                            clipboard = nil
                            folder = root
                            reload()
                        }

                        Button("Abrir carpeta externa") {
                            openingFolder = true
                        }

                        Button("Free Fire - Documentos") {
                            notify("Selecciona una carpeta compartida por el juego, si está disponible en Archivos.")
                        }

                        Button("Actualizar") {
                            reload()
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .onAppear {
                reload()
            }
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                do {
                    for url in try result.get() {
                        let access = url.startAccessingSecurityScopedResource()
                        defer {
                            if access {
                                url.stopAccessingSecurityScopedResource()
                            }
                        }

                        try fm.copyItem(
                            at: url,
                            to: availableURL(url.lastPathComponent)
                        )
                    }
                    reload()
                    notify("Archivos importados correctamente")
                } catch {
                    reload()
                    notify(error.localizedDescription)
                }
            }
            .sheet(isPresented: $openingFolder) {
                FolderPicker { url in
                    if url.startAccessingSecurityScopedResource() {
                        externalFolder?.stopAccessingSecurityScopedResource()
                        externalFolder = url
                        clipboard = nil
                        folder = url
                        reload()
                    } else {
                        notify("No se obtuvo permiso para abrir esta carpeta.")
                    }
                    openingFolder = false
                }
            }
            .sheet(isPresented: $renaming) {
                nameEditor("Renombrar") {
                    guard let file = selected else { return }
                    perform {
                        try validateName()
                        try fm.moveItem(
                            at: file,
                            to: folder.appendingPathComponent(newName)
                        )
                    }
                    renaming = false
                }
            }
            .sheet(isPresented: $creating) {
                nameEditor("Nueva carpeta") {
                    perform {
                        try validateName()
                        try fm.createDirectory(
                            at: folder.appendingPathComponent(newName),
                            withIntermediateDirectories: false
                        )
                    }
                    creating = false
                }
            }
            .sheet(isPresented: Binding(
                get: { sharing != nil },
                set: { if !$0 { sharing = nil } }
            )) {
                if let file = sharing {
                    ShareSheet(url: file)
                }
            }
            .confirmationDialog(
                "¿Eliminar este archivo?",
                isPresented: $deleting
            ) {
                Button("Eliminar", role: .destructive) {
                    if let file = selected {
                        perform {
                            try fm.removeItem(at: file)
                        }
                    }
                }
                Button("Cancelar", role: .cancel) {}
            }
            .alert("S1NOSUKE", isPresented: $showMessage) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(message)
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    func tool(
        _ title: String,
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.title2)
                Text(title)
                    .font(.caption)
            }
        }
    }

    func nameEditor(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        NavigationView {
            Form {
                TextField("Nombre", text: $newName)
                Button("Guardar", action: action)
                Button("Cancelar") {
                    creating = false
                    renaming = false
                }
            }
            .navigationTitle(title)
        }
    }

    func validateName() throws {
        if newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            newName.contains("/") ||
            newName == "." ||
            newName == ".." {
            throw NSError(
                domain: "S1NOSUKE",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey: "Nombre no válido"
                ]
            )
        }
    }

    func reload() {
        do {
            files = try fm.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: nil,
                options: []
            ).sorted {
                if isFolder($0) != isFolder($1) {
                    return isFolder($0)
                }
                return $0.lastPathComponent.localizedStandardCompare(
                    $1.lastPathComponent
                ) == .orderedAscending
            }
        } catch {
            files = []
            notify(error.localizedDescription)
        }
    }

    func isFolder(_ url: URL) -> Bool {
        var directory: ObjCBool = false
        fm.fileExists(
            atPath: url.path,
            isDirectory: &directory
        )
        return directory.boolValue
    }

    func availableURL(_ name: String) -> URL {
        var destination = folder.appendingPathComponent(name)
        var number = 1

        while fm.fileExists(atPath: destination.path) {
            destination = folder.appendingPathComponent(
                "\(number)_\(name)"
            )
            number += 1
        }

        return destination
    }

    func paste() {
        guard let file = clipboard else {
            notify("Primero copia o corta un archivo")
            return
        }

        perform {
            if isFolder(file) &&
                (folder.path == file.path ||
                 folder.path.hasPrefix(file.path + "/")) {
                throw NSError(
                    domain: "S1NOSUKE",
                    code: 2,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                        "No puedes pegar una carpeta dentro de sí misma"
                    ]
                )
            }

            let destination = availableURL(file.lastPathComponent)

            if cutting {
                try fm.moveItem(at: file, to: destination)
                clipboard = nil
                cutting = false
            } else {
                try fm.copyItem(at: file, to: destination)
            }
        }
    }

    func extract(_ file: URL) {
        perform {
            let destination = availableURL(
                file.deletingPathExtension().lastPathComponent
            )

            try fm.createDirectory(
                at: destination,
                withIntermediateDirectories: false
            )

            do {
                try fm.unzipItem(
                    at: file,
                    to: destination
                )
            } catch {
                try? fm.removeItem(at: destination)
                throw error
            }
        }
    }

    func perform(_ action: () throws -> Void) {
        do {
            try action()
            reload()
            notify("Operación completada")
        } catch {
            notify(error.localizedDescription)
        }
    }

    func notify(_ text: String) {
        message = text
        showMessage = true
    }
}

struct FolderPicker: UIViewControllerRepresentable {
    var onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(
        context: Context
    ) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.folder],
            asCopy: false
        )
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(
        _ controller: UIDocumentPickerViewController,
        context: Context
    ) {}

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        var onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            if let url = urls.first {
                onPick(url)
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: [url],
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}
