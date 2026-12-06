import SwiftUI
import UIKit
import UniformTypeIdentifiers
import ZIPFoundation
import QuickLook

struct ContentView: View {
    private let fm = FileManager.default

    @State private var folder = FileManager.default.urls(
        for: .documentDirectory,
        in: .userDomainMask
    )[0]

    @State private var files: [URL] = []
    @State private var search = ""
    @State private var picker: PickerMode?
    @State private var external: URL?
    @State private var clipboard: URL?
    @State private var cutting = false
    @State private var message = ""
    @State private var showMessage = false
    @State private var selected: URL?
    @State private var newName = ""
    @State private var editingName = false
    @State private var creating = false
    @State private var applications = false
    @State private var openAfterApps = false
    @State private var appSearch = ""
    @State private var deleting = false
    @State private var preview: URL?

    enum PickerMode: String, Identifiable {
        case files
        case folders

        var id: String { rawValue }
    }

    var documents: URL {
        fm.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]
    }

    var root: URL {
        external ?? documents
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

                    Text(folder.lastPathComponent)
                        .font(.headline)

                    Spacer()

                    Button {
                        reload()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .padding()

                TextField("Buscar archivos", text: $search)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .padding(.horizontal)

                HStack {
                    Text("Archivos: \(files.count)")
                    Spacer()
                    Text("S1NOSUKE")
                }
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal)

                List {
                    ForEach(files.filter {
                        search.isEmpty ||
                        $0.lastPathComponent
                            .localizedCaseInsensitiveContains(search)
                    }, id: \.self) { file in

                        HStack {
                            Button {
                                if isFolder(file) {
                                    folder = file
                                    reload()
                                } else {
                                    preview = file
                                }
                            } label: {
                                Label(
                                    file.lastPathComponent,
                                    systemImage: isFolder(file)
                                    ? "folder.fill"
                                    : "doc.fill"
                                )
                                .foregroundColor(.primary)
                            }
                            .buttonStyle(BorderlessButtonStyle())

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
                                    creating = false
                                    editingName = true
                                }

                                if file.pathExtension.lowercased() == "zip" {
                                    Button("Extraer ZIP") {
                                        extract(file)
                                    }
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
                }

                Divider()

                HStack {
                    tool("Importar", "square.and.arrow.down") {
                        picker = .files
                    }

                    Spacer()

                    tool("Carpeta", "folder.badge.plus") {
                        creating = true
                        newName = ""
                        editingName = true
                    }

                    Spacer()

                    tool("Pegar", "doc.on.clipboard") {
                        paste()
                    }

                    Spacer()

                    tool("Apps", "square.grid.2x2") {
                        applications = true
                    }
                }
                .padding()
            }
            .navigationTitle("S1NOSUKE FILZA")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Mis documentos") {
                            external?.stopAccessingSecurityScopedResource()
                            external = nil
                            clipboard = nil
                            folder = documents
                            reload()
                        }

                        Button("Abrir carpeta externa") {
                            picker = .folders
                        }

                        Button("Free Fire - Documentos") {
                            picker = .folders
                        }

                        Button("Ubicaciones") {
                            applications = true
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
            .sheet(item: $picker) { mode in
                NativePicker(
                    folders: mode == .folders
                ) { urls in
                    picker = nil

                    DispatchQueue.main.async {
                        if mode == .folders {
                            if let url = urls.first {
                                openFolder(url)
                            }
                        } else {
                            importFiles(urls)
                        }
                    }
                }
            }
            .sheet(
                isPresented: $applications,
                onDismiss: {
                    if openAfterApps {
                        openAfterApps = false
                        picker = .folders
                    }
                }
            ) {
                NavigationView {
                    List {
                        TextField(
                            "Buscar aplicaciones",
                            text: $appSearch
                        )

                        ForEach(
                            [
                                "Free Fire",
                                "Free Fire MAX",
                                "Mis archivos",
                                "Otras aplicaciones"
                            ].filter {
                                appSearch.isEmpty ||
                                $0.localizedCaseInsensitiveContains(appSearch)
                            },
                            id: \.self
                        ) { app in
                            Button {
                                openAfterApps = true
                                applications = false
                            } label: {
                                VStack(alignment: .leading) {
                                    Label(
                                        app,
                                        systemImage: "folder.fill"
                                    )

                                    Text("Seleccionar carpeta autorizada")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }

                        Text("Selecciona una ubicación disponible en Archivos. Esta lista contiene accesos directos, no detecta las aplicaciones instaladas.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .navigationTitle("Aplicaciones")
                    .toolbar {
                        Button("Cerrar") {
                            applications = false
                        }
                    }
                }
            }
            .sheet(isPresented: $editingName) {
                NavigationView {
                    Form {
                        TextField("Nombre", text: $newName)

                        Button("Guardar") {
                            saveName()
                        }

                        Button("Cancelar") {
                            editingName = false
                        }
                    }
                    .navigationTitle(
                        creating ? "Nueva carpeta" : "Renombrar"
                    )
                }
            }
            .quickLookPreview($preview)
            .confirmationDialog(
                "¿Eliminar archivo?",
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
            .alert("S1NOSUKE FILZA", isPresented: $showMessage) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(message)
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .preferredColorScheme(.dark)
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
            .padding(5)
            .contentShape(Rectangle())
        }
        .buttonStyle(BorderlessButtonStyle())
    }

    func reload() {
        do {
            files = try fm.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: nil
            ).sorted {
                $0.lastPathComponent.localizedStandardCompare(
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

    func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }

        var imported = 0
        var extracted = 0
        var errors: [String] = []

        for url in urls {
            let access = url.startAccessingSecurityScopedResource()

            defer {
                if access {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let destination = availableURL(
                    url.lastPathComponent
                )

                try fm.copyItem(
                    at: url,
                    to: destination
                )

                imported += 1

                if destination.pathExtension.lowercased() == "zip" {
                    try unzip(destination)
                    extracted += 1
                }
            } catch {
                errors.append(
                    url.lastPathComponent + ": " +
                    error.localizedDescription
                )
            }
        }

        reload()

        var report = "Importados: \(imported)\nZIP extraídos: \(extracted)"

        if !errors.isEmpty {
            report += "\n" + errors.joined(separator: "\n")
        }

        notify(report)
    }

    func openFolder(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else {
            notify("iOS no concedió acceso a esta carpeta")
            return
        }

        external?.stopAccessingSecurityScopedResource()
        external = url
        clipboard = nil
        folder = url
        reload()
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
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                        "No puedes pegar dentro de la misma carpeta"
                    ]
                )
            }

            let destination = availableURL(
                file.lastPathComponent
            )

            if cutting {
                try fm.moveItem(
                    at: file,
                    to: destination
                )

                clipboard = nil
                cutting = false
            } else {
                try fm.copyItem(
                    at: file,
                    to: destination
                )
            }
        }
    }

    func unzip(_ file: URL) throws {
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

    func extract(_ file: URL) {
        perform {
            try unzip(file)
        }
    }

    func saveName() {
        let name = newName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !name.isEmpty,
              !name.contains("/"),
              name != ".",
              name != ".." else {

            editingName = false
            notify("Nombre no válido")
            return
        }

        editingName = false

        perform {
            let destination = folder.appendingPathComponent(name)

            if creating {
                try fm.createDirectory(
                    at: destination,
                    withIntermediateDirectories: false
                )
            } else if let file = selected {
                if file != destination {
                    try fm.moveItem(
                        at: file,
                        to: destination
                    )
                }
            }
        }
    }

    func perform(_ action: () throws -> Void) {
        do {
            try action()
            reload()
            notify("Operación completada correctamente")
        } catch {
            reload()
            notify(error.localizedDescription)
        }
    }

    func notify(_ text: String) {
        message = text
        showMessage = true
    }
}

struct NativePicker: UIViewControllerRepresentable {
    let folders: Bool
    let completion: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(completion: completion)
    }

    func makeUIViewController(
        context: Context
    ) -> UIDocumentPickerViewController {

        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: folders ? [.folder] : [.item],
            asCopy: !folders
        )

        picker.allowsMultipleSelection = !folders
        picker.delegate = context.coordinator

        return picker
    }

    func updateUIViewController(
        _ controller: UIDocumentPickerViewController,
        context: Context
    ) {}

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let completion: ([URL]) -> Void

        init(completion: @escaping ([URL]) -> Void) {
            self.completion = completion
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            completion(urls)
        }

        func documentPickerWasCancelled(
            _ controller: UIDocumentPickerViewController
        ) {
            completion([])
        }
    }
}
