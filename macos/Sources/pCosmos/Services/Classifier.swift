import Foundation

public struct ServiceMatch: Equatable {
    public let name: String
    public let category: ServiceCategory
    public let description: String

    init(_ name: String, _ category: ServiceCategory, _ description: String) {
        self.name = name
        self.category = category
        self.description = description
    }
}

/// Turns raw process facts into the names, categories and roles the interface shows, for Macs and Windows servers.
/// Follows `windows/src-tauri/src/classify.rs`, so both editions name things alike.
public enum Classifier {
    /// True when `word` appears in `text` as a whole word, so "vite" does not match "invite".
    static func hasWord(_ text: String, _ word: String) -> Bool {
        var from = text.startIndex
        while let range = text.range(of: word, range: from..<text.endIndex) {
            let before = range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : " "
            let after = range.upperBound < text.endIndex ? text[range.upperBound] : " "
            if !before.isLetter, !before.isNumber, !after.isLetter, !after.isNumber { return true }
            from = range.upperBound
        }
        return false
    }

    static func withoutExe(_ name: String) -> String {
        name.lowercased().hasSuffix(".exe") ? String(name.dropLast(4)) : name
    }

    /// The outermost app a Mac process belongs to: "Google Chrome" for all of Chrome's helpers.
    public static func appBundleName(_ path: String) -> String {
        guard path.hasPrefix("/"), let end = path.range(of: ".app/") else { return "" }
        return path[..<end.lowerBound].split(separator: "/").last.map(String.init) ?? ""
    }

    // MARK: - Services

    public static func matchByName(name: String, command: String, executable: String = "") -> ServiceMatch? {
        let n = withoutExe(name).lowercased()
        let c = command.lowercased()
        let app = appBundleName(executable).lowercased()
        func cmd(_ words: String...) -> Bool { words.contains { c.contains($0) } }
        func word(_ words: String...) -> Bool { words.contains { hasWord(c, $0) } }
        func named(_ parts: String...) -> Bool { parts.contains { n.contains($0) } }

        // macOS itself comes first: its tools live in protected folders, so the names can't be mistaken.
        if ["/System/", "/usr/libexec/", "/usr/sbin/", "/sbin/"].contains(where: executable.hasPrefix) {
            if app == "safari" { return ServiceMatch("Safari", .browser, "Web browser") }
            if executable.hasPrefix("/System/Applications/") { return ServiceMatch(appBundleName(executable), .productivity, "App that comes with macOS") }
            if n == "controlcenter" { return ServiceMatch("Control Center", .system, "Menu bar controls and AirPlay receiver") }
            if n == "sshd" || n.hasPrefix("sshd-") { return ServiceMatch("SSH Server", .system, "OpenSSH server") }
            if n.hasPrefix("com.apple.webkit") { return ServiceMatch("WebKit", .browser, "Web content of Safari and other apps") }
            return ServiceMatch(app.isEmpty ? name : appBundleName(executable), .system, "Part of macOS")
        }

        // AI
        if named("ollama") || cmd("ollama") { return ServiceMatch("Ollama", .ai, "Local LLM server") }
        if named("lmstudio", "lm studio") || cmd("lm-studio", "lm studio") { return ServiceMatch("LM Studio", .ai, "Local LLM studio") }
        if word("comfyui") { return ServiceMatch("ComfyUI", .ai, "Stable Diffusion node editor") }
        if cmd("stable-diffusion", "automatic1111") { return ServiceMatch("Stable Diffusion", .ai, "Image generation") }
        if cmd("llama-server", "llama.cpp") { return ServiceMatch("llama.cpp", .ai, "LLM inference") }
        if word("vllm") { return ServiceMatch("vLLM", .ai, "LLM serving") }
        if cmd("mlx_lm", "mlx-lm", "mlx.server") { return ServiceMatch("Apple MLX", .ai, "LLM inference on Apple silicon") }
        if word("whisper") { return ServiceMatch("Whisper", .ai, "Speech recognition") }
        if cmd("jupyter") { return ServiceMatch("Jupyter", .ai, "Interactive computing") }
        if cmd("tensorboard") { return ServiceMatch("TensorBoard", .ai, "ML visualization") }
        if word("chroma") { return ServiceMatch("ChromaDB", .ai, "Vector database") }
        if named("qdrant") || cmd("qdrant") { return ServiceMatch("Qdrant", .ai, "Vector search") }
        if cmd("open-webui", "open_webui") { return ServiceMatch("Open WebUI", .ai, "LLM chat interface") }
        if cmd("langflow", "flowise") { return ServiceMatch("Langflow / Flowise", .ai, "AI workflow builder") }
        // Web
        if cmd("next-server") || (word("next") && word("dev", "start")) { return ServiceMatch("Next.js", .web, "React framework") }
        if word("vite") { return ServiceMatch("Vite", .web, "Frontend build tool") }
        if cmd("webpack") { return ServiceMatch("Webpack", .web, "Module bundler") }
        if word("astro") { return ServiceMatch("Astro", .web, "Web framework") }
        if cmd("nuxt") { return ServiceMatch("Nuxt", .web, "Vue framework") }
        if word("remix") { return ServiceMatch("Remix", .web, "React framework") }
        if cmd("svelte") { return ServiceMatch("SvelteKit", .web, "Svelte framework") }
        if word("angular") { return ServiceMatch("Angular", .web, "Angular framework") }
        // Containers
        if named("orbstack") || app == "orbstack" { return ServiceMatch("OrbStack", .container, "Containers and Linux machines") }
        if named("docker") || word("docker") { return ServiceMatch("Docker", .container, "Container runtime") }
        if cmd("containerd") { return ServiceMatch("containerd", .container, "Container runtime") }
        if word("k3s") || cmd("kube") { return ServiceMatch("Kubernetes", .container, "Orchestration") }
        // Databases
        if n.hasPrefix("postgres") || n.hasPrefix("pg_") { return ServiceMatch("PostgreSQL", .database, "Relational database") }
        if named("mysql", "mariadb") { return ServiceMatch("MySQL", .database, "Relational database") }
        if n.hasPrefix("redis") { return ServiceMatch("Redis", .database, "Key-value store") }
        if named("mongod", "mongos") { return ServiceMatch("MongoDB", .database, "Document database") }
        if n == "sqlservr" { return ServiceMatch("SQL Server", .database, "Microsoft SQL Server") }
        // Tunnels
        if named("cloudflared") { return ServiceMatch("Cloudflare Tunnel", .tunnel, "Secure tunnel") }
        if named("ngrok") { return ServiceMatch("Ngrok", .tunnel, "Localhost tunnel") }
        if named("caddy") { return ServiceMatch("Caddy", .tunnel, "Web server") }
        if named("nginx") { return ServiceMatch("Nginx", .tunnel, "Web server / proxy") }
        // Backend
        if n == "w3wp" { return ServiceMatch("IIS Worker", .backend, "IIS application pool") }
        if cmd("uvicorn") { return ServiceMatch("Uvicorn", .backend, "ASGI server") }
        if cmd("gunicorn") { return ServiceMatch("Gunicorn", .backend, "WSGI server") }
        if word("django") || cmd("manage.py runserver") { return ServiceMatch("Django", .backend, "Python framework") }
        if word("flask") { return ServiceMatch("Flask", .backend, "Python microframework") }
        if cmd("fastapi") { return ServiceMatch("FastAPI", .backend, "Python API framework") }
        if word("rails") || n == "puma" || n.hasPrefix("puma ") { return ServiceMatch("Rails", .backend, "Ruby framework") }
        if word("spring") { return ServiceMatch("Spring", .backend, "Java framework") }
        if n == "node" { return ServiceMatch("Node.js", .backend, "JavaScript runtime") }
        if n == "bun" { return ServiceMatch("Bun", .backend, "JS runtime") }
        if n == "deno" { return ServiceMatch("Deno", .backend, "JS/TS runtime") }
        // Editors
        if n == "code" || app == "visual studio code" || cmd("vscode", "code-server") { return ServiceMatch("Visual Studio Code", .ide, "VS Code editor & extension host") }
        if n == "cursor" || app == "cursor" { return ServiceMatch("Cursor IDE", .ide, "AI-first code editor") }
        if named("windsurf") || cmd("windsurf") { return ServiceMatch("Windsurf IDE", .ide, "AI-powered developer environment") }
        if named("antigravity") || cmd("antigravity") { return ServiceMatch("Antigravity IDE", .ide, "Agentic developer environment") }
        if n == "zed" || app == "zed" { return ServiceMatch("Zed Editor", .ide, "High-performance code editor") }
        if app == "xcode" || n == "sourcekit-lsp" || n == "sourcekitservice" { return ServiceMatch("Xcode", .ide, "Apple's development environment") }
        if app == "simulator" { return ServiceMatch("iOS Simulator", .ide, "Simulated Apple devices") }
        for (key, title) in editors where named(key) || app.hasPrefix(key) {
            return ServiceMatch(title, .ide, "Code editor or IDE")
        }
        // Language servers
        if named("tsserver") || cmd("tsserver.js", "typescript-language-server") { return ServiceMatch("TypeScript Language Server", .ide, "TypeScript / JavaScript LSP daemon") }
        if named("rust-analyzer") || cmd("rust-analyzer") { return ServiceMatch("Rust Analyzer", .ide, "Rust language server") }
        if named("gopls") || cmd("gopls") { return ServiceMatch("Go Language Server (gopls)", .ide, "Go LSP daemon") }
        if named("pyright") || cmd("pyright", "pylance") { return ServiceMatch("Pyright / Pylance", .ide, "Python type checker & language server") }
        if named("omnisharp") || cmd("omnisharp") { return ServiceMatch("OmniSharp", .ide, "C# / .NET language server") }
        if named("clangd") || cmd("clangd") { return ServiceMatch("Clangd", .ide, "C/C++ language server") }
        // Browsers
        if n == "msedgewebview2" { return ServiceMatch("WebView2 Runtime", .other, "Web views embedded in desktop apps") }
        for (key, title) in browsers where n == key || n.hasPrefix(key + " ") || app == key {
            return ServiceMatch(title, .browser, "Web browser")
        }
        if named("firefox") { return ServiceMatch("Mozilla Firefox", .browser, "Web browser") }
        // Games
        for (key, title) in games where named(key) || app.contains(key) {
            return ServiceMatch(title, .games, "Game or game launcher")
        }
        if n == "cs2" || n == "csgo" { return ServiceMatch("Counter-Strike", .games, "Valve Counter-Strike 2") }
        if n == "dota2" { return ServiceMatch("Dota 2", .games, "Valve Dota 2") }
        if n.hasSuffix("-shipping") { return ServiceMatch("Unreal Game", .games, "Unreal Engine game process") }
        // Productivity
        for (key, title) in productivity where named(key) || app.contains(key) {
            return ServiceMatch(title, .productivity, "Desktop app")
        }
        if n.hasPrefix("zoom") { return ServiceMatch("Zoom", .productivity, "Video meetings & conferencing") }
        // Windows
        if let title = windowsServices[n] { return ServiceMatch(title, .system, "Part of Windows") }
        return nil
    }

    private static let editors = [
        ("idea64", "IntelliJ IDEA"), ("intellij idea", "IntelliJ IDEA"), ("pycharm", "PyCharm"), ("webstorm", "WebStorm"),
        ("goland", "GoLand"), ("rider64", "JetBrains Rider"), ("clion", "CLion"), ("datagrip", "DataGrip"), ("rubymine", "RubyMine"),
        ("phpstorm", "PhpStorm"), ("studio64", "Android Studio"), ("android studio", "Android Studio"), ("devenv", "Visual Studio"),
        ("msvsmon", "VS Remote Debugger"), ("sublime_text", "Sublime Text"), ("sublime text", "Sublime Text"),
        ("eclipse", "Eclipse IDE"), ("nvim", "Neovim"),
    ]
    private static let browsers = [
        ("google chrome", "Google Chrome"), ("chrome", "Google Chrome"), ("safari", "Safari"), ("microsoft edge", "Microsoft Edge"),
        ("msedge", "Microsoft Edge"), ("brave browser", "Brave Browser"), ("brave", "Brave Browser"), ("opera", "Opera"),
        ("vivaldi", "Vivaldi"), ("arc", "Arc Browser"), ("tor", "Tor Browser"), ("tor browser", "Tor Browser"), ("chromium", "Chromium"),
    ]
    private static let games = [
        ("steam", "Steam"), ("epicgames", "Epic Games"), ("epic games", "Epic Games"), ("epicwebhelper", "Epic Games"),
        ("riotclient", "Riot Games"), ("valorant", "Riot Games"), ("leagueclient", "Riot Games"), ("league of legends", "Riot Games"),
        ("battle.net", "Battle.net"), ("eadesktop", "EA Desktop"), ("ubisoftconnect", "Ubisoft Connect"),
        ("galaxyclient", "GOG Galaxy"), ("roblox", "Roblox"), ("minecraft", "Minecraft"),
    ]
    private static let productivity = [
        ("notion", "Notion"), ("slack", "Slack"), ("discord", "Discord"), ("obsidian", "Obsidian"), ("spotify", "Spotify"),
        ("microsoft teams", "Microsoft Teams"), ("ms-teams", "Microsoft Teams"), ("msteams", "Microsoft Teams"), ("figma", "Figma"),
        ("telegram", "Telegram"), ("whatsapp", "WhatsApp"), ("zoom.us", "Zoom"),
    ]
    private static let windowsServices = [
        "svchost": "Windows Service Host", "sshd": "SSH Server", "wsmprovhost": "PowerShell Remoting", "lsass": "LSASS",
        "system": "System", "services": "Services", "spoolsv": "Print Spooler", "wininit": "WinInit", "csrss": "CSRSS",
        "smss": "SMSS", "searchhost": "Windows Search", "searchindexer": "Windows Search",
    ]

    /// Bare language runtimes. Checked after the port table, which usually says more.
    public static func matchRuntime(_ name: String) -> ServiceMatch? {
        let n = withoutExe(name).lowercased()
        switch n {
        case "java", "javaw": return ServiceMatch("Java", .backend, "Java runtime")
        case "dotnet": return ServiceMatch(".NET", .backend, ".NET runtime")
        case "ruby": return ServiceMatch("Ruby", .backend, "Ruby runtime")
        case "php", "php-cgi", "php-fpm": return ServiceMatch("PHP", .backend, "PHP runtime")
        default: return n.hasPrefix("python") ? ServiceMatch("Python", .backend, "Python runtime") : nil
        }
    }

    public static func isGeneric(_ service: String) -> Bool {
        ["Node.js", "Bun", "Deno", "Python", "Ruby", "Java", ".NET", "PHP", unknownService].contains(service)
    }

    public static let unknownService = "Unknown Service"

    // MARK: - Projects

    private static let skippedFolders: Set<String> = [
        "users", "user", "personal", "projects", "work", "developer", "repos", "workspace", "src", "poc", "development", "dev",
        "documents", "desktop", "home", "appdata", "local", "roaming", "programs", "program files", "program files (x86)",
        "windows", "system32", "syswow64", "temp", "tmp", "volumes",
    ]

    /// The last folders of a path that say something about the project, at most three.
    public static func projectFolder(_ path: String, home: String = "") -> String {
        var path = path.replacingOccurrences(of: "\\", with: "/")
        if ["/System", "/Library", "/Applications", "/usr", "/bin", "/sbin", "/opt", "/private", "/var", "/etc", "/dev"].contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            return ""
        }
        if !home.isEmpty, path == home || path.hasPrefix(home + "/") {
            path = String(path.dropFirst(home.count))
            if path.hasPrefix("/Library") { return "" }
        }
        let parts = path.split(separator: "/").map(String.init).filter { !skippedFolders.contains($0.lowercased()) && !$0.contains(":") }
        return parts.suffix(3).joined(separator: "/")
    }

    /// The folder of the script a runtime was started with, for machines that don't report working folders.
    /// Empty for relative paths, which say nothing about where the project is.
    public static func scriptFolder(_ command: String) -> String {
        let extensions = [".js", ".mjs", ".cjs", ".ts", ".py", ".dll", ".jar", ".rb", ".php"]
        // Text between quotes is one argument; the rest splits at spaces. The first argument is the runtime itself.
        var args: [String] = []
        for (i, part) in command.components(separatedBy: "\"").enumerated() {
            if i % 2 == 1 { args.append(part) } else { args += part.split(whereSeparator: \.isWhitespace).map(String.init) }
        }
        let script = args.dropFirst().first { arg in
            let lower = arg.lowercased()
            let absolute = arg.hasPrefix("/") || arg.dropFirst().hasPrefix(":")
            return absolute && extensions.contains(where: lower.hasSuffix)
        }
        guard let script else { return "" }
        var folder: Substring
        if let modules = script.range(of: "node_modules") {
            folder = script[..<modules.lowerBound]
        } else {
            folder = script[..<(script.lastIndex { $0 == "/" || $0 == "\\" } ?? script.startIndex)]
        }
        while let last = folder.last, last == "/" || last == "\\" { folder.removeLast() }
        return String(folder)
    }

    // MARK: - Roles and groups

    /// What this process does inside its app, or empty when there is nothing to add.
    public static func role(name: String, command: String) -> String {
        let n = withoutExe(name).lowercased()
        let c = command.lowercased()
        if ["language_server", "gopls", "pyright", "rust-analyzer", "sourcekit-lsp"].contains(where: n.contains) || c.contains("language_server") {
            return "Language server"
        }
        if n.contains("ripgrep") || n == "rg" { return "Search (ripgrep)" }
        if n == "git" || n.hasPrefix("git-") { return "Git" }
        // IIS names the application pool on the command line: w3wp.exe -ap "Shop" -v ...
        if n == "w3wp", let start = command.range(of: "-ap \"") {
            return "App pool: \(command[start.upperBound...].prefix { $0 != "\"" })"
        }
        if c.contains("--type=renderer") || n.hasSuffix("(renderer)") { return "Renderer" }
        if c.contains("--type=gpu-process") || n.hasSuffix("(gpu)") { return "GPU" }
        if c.contains("--type=utility") {
            if c.contains("networkservice") { return "Network service" }
            if c.contains("audioservice") { return "Audio service" }
            if c.contains("storage") { return "Storage service" }
            return "Utility"
        }
        if c.contains("crashpad") { return "Crash reporter" }
        if c.contains("extensionhost") || c.contains("extension-host") || n.hasSuffix("(plugin)") { return "Extension host" }
        if c.contains("--inspect") { return "Debugger" }

        let scripts: [String]
        if ["node", "bun", "deno"].contains(where: n.contains) {
            scripts = [".js", ".ts", ".mjs", ".cjs"]
        } else if n.contains("python") {
            scripts = [".py"]
        } else {
            return ""
        }
        for part in command.split(whereSeparator: \.isWhitespace).dropFirst() {
            let clean = part.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            if scripts.contains(where: clean.lowercased().hasSuffix) {
                return clean.split { $0 == "/" || $0 == "\\" }.last.map(String.init) ?? ""
            }
        }
        return ""
    }

    public static func group(name: String, service: String, project: String, executable: String) -> String {
        if !isGeneric(service) { return service }
        if !project.isEmpty { return project }
        if service != unknownService { return service }
        let app = appBundleName(executable)
        if !app.isEmpty { return app }
        let clean = withoutExe(name)
        return clean.isEmpty ? "Other Services" : clean
    }
}
