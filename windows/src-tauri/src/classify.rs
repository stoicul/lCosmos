//! Turns raw process facts into the names, categories and roles the interface shows.

/// True when `word` appears in `hay` as a whole word, so "vite" does not match "invite".
fn has_word(hay: &str, word: &str) -> bool {
    let mut from = 0;
    while let Some(i) = hay[from..].find(word) {
        let (start, end) = (from + i, from + i + word.len());
        let before = hay[..start].chars().next_back();
        let after = hay[end..].chars().next();
        if !before.is_some_and(char::is_alphanumeric) && !after.is_some_and(char::is_alphanumeric) {
            return true;
        }
        from = end;
    }
    false
}

// ─── Known Ports ───────────────────────────────────────

pub fn get_known_port(port: u16) -> Option<(&'static str, &'static str, &'static str)> {
    match port {
        11434 => Some(("Ollama", "ai", "Local LLM inference server")),
        1234 => Some(("LM Studio", "ai", "Local language model studio")),
        8188 => Some(("ComfyUI", "ai", "Stable Diffusion node editor")),
        7860 | 7861 => Some(("Gradio / SD WebUI", "ai", "AI model web interface")),
        6333 | 6334 => Some(("Qdrant", "ai", "Vector similarity search engine")),
        19530 => Some(("Milvus", "ai", "Vector database for AI")),
        1337 => Some(("Jan AI", "ai", "Local AI assistant")),
        5005 => Some(("Rasa / Langflow", "ai", "AI workflow engine")),
        3000 => Some(("Next.js / React", "web", "React development server")),
        3001 | 3002 => Some(("React Dev Server", "web", "Frontend dev server")),
        4200 => Some(("Angular CLI", "web", "Angular development server")),
        5173 | 5174 => Some(("Vite", "web", "Fast frontend build tool")),
        8080 => Some(("HTTP Dev Server", "web", "General HTTP development server")),
        8888 => Some(("Jupyter Notebook", "web", "Interactive computing")),
        4321 => Some(("Astro", "web", "Astro web framework")),
        6006 => Some(("Storybook / TensorBoard", "web", "UI component explorer")),
        4000 => Some(("Phoenix / GraphQL", "backend", "Backend API server")),
        5000 => Some(("Flask / API Server", "backend", "Python web server")),
        5001 => Some(("Flask Alt / Kobold", "backend", "Backend service")),
        8000 => Some(("Django / FastAPI", "backend", "Python ASGI/WSGI server")),
        8081 => Some(("Metro Bundler", "backend", "React Native bundler")),
        9000 => Some(("SonarQube / MinIO", "backend", "Code quality / Object storage")),
        // IDEs & Developer Tools
        63342 | 63343 => Some(("JetBrains IDE Web Server", "ide", "JetBrains IDE built-in REST API and web preview")),
        6942 => Some(("JetBrains Toolbox / IPC", "ide", "JetBrains Toolbox local IPC server")),
        9229 => Some(("Node.js V8 Inspector", "ide", "V8 debug & Chrome DevTools protocol")),
        9222 => Some(("DevTools Debug Port", "ide", "Chrome / Edge DevTools remote debug socket")),
        4020 | 4022 | 4024 | 4026 => Some(("Visual Studio Debugger", "ide", "Visual Studio Remote Debugger (msvsmon)")),
        5432 | 5433 => Some(("PostgreSQL", "database", "Relational database")),
        3306 | 33060 => Some(("MySQL", "database", "Relational database")),
        6379 | 6380 => Some(("Redis", "database", "In-memory key-value store")),
        27017 | 27018 => Some(("MongoDB", "database", "Document database")),
        9200 | 9300 => Some(("Elasticsearch", "database", "Search and analytics engine")),
        11211 => Some(("Memcached", "database", "Distributed memory cache")),
        8529 => Some(("ArangoDB", "database", "Multi-model database")),
        7474 | 7687 => Some(("Neo4j", "database", "Graph database")),
        1433 | 1434 => Some(("SQL Server", "database", "Microsoft SQL Server")),
        1521 => Some(("Oracle Database", "database", "Relational database")),
        5672 | 15672 => Some(("RabbitMQ", "backend", "Message broker")),
        9092 => Some(("Kafka", "backend", "Event streaming broker")),
        9042 => Some(("Cassandra", "database", "Wide-column store")),
        8086 => Some(("InfluxDB", "database", "Time series database")),
        2379 => Some(("etcd", "database", "Distributed key-value store")),
        2375 | 2376 => Some(("Docker Engine", "container", "Container runtime API")),
        6443 | 8443 | 10250 => Some(("Kubernetes", "container", "Container orchestration")),
        9090 | 9093 => Some(("Prometheus", "container", "Monitoring and alerting")),
        3100 => Some(("Grafana Loki", "container", "Log aggregation system")),
        80 => Some(("HTTP", "tunnel", "Web server")),
        443 => Some(("HTTPS", "tunnel", "Secure web server")),
        4040 => Some(("Ngrok", "tunnel", "Secure tunnel to localhost")),
        7000 => Some(("Caddy", "tunnel", "Reverse proxy / web server")),
        1080 => Some(("SOCKS Proxy", "tunnel", "SOCKS proxy server")),
        1025 | 8025 => Some(("MailHog", "tunnel", "Email testing tool")),
        22 => Some(("SSH", "system", "Secure shell server")),
        53 => Some(("DNS", "system", "Domain name resolution")),
        67 | 68 => Some(("DHCP", "system", "Dynamic host configuration")),
        123 => Some(("NTP", "system", "Network time protocol")),
        135 => Some(("RPC", "system", "Remote procedure call")),
        445 => Some(("SMB", "system", "Windows file sharing")),
        500 => Some(("IPSec", "system", "VPN/IPSec")),
        5985 | 5986 | 47001 => Some(("WinRM", "system", "Windows remote management")),
        139 => Some(("NetBIOS", "system", "Windows file sharing (legacy)")),
        3389 => Some(("RDP", "system", "Remote desktop protocol")),
        5353 => Some(("mDNS", "system", "Multicast DNS")),
        _ => None,
    }
}

pub fn match_service_by_name(name: &str, cmd: &str) -> Option<(&'static str, &'static str, &'static str)> {
    let n = name.to_lowercase();
    let c = cmd.to_lowercase();
    // AI
    if n.contains("ollama") || c.contains("ollama") { return Some(("Ollama", "ai", "Local LLM server")); }
    if n.contains("lmstudio") || c.contains("lm-studio") { return Some(("LM Studio", "ai", "Local LLM studio")); }
    if has_word(&c, "comfyui") { return Some(("ComfyUI", "ai", "SD node editor")); }
    if c.contains("stable-diffusion") || c.contains("automatic1111") { return Some(("Stable Diffusion", "ai", "Image generation")); }
    if c.contains("llama-server") || c.contains("llama.cpp") { return Some(("llama.cpp", "ai", "LLM inference")); }
    if has_word(&c, "vllm") { return Some(("vLLM", "ai", "LLM serving")); }
    if has_word(&c, "whisper") { return Some(("Whisper", "ai", "Speech recognition")); }
    if c.contains("jupyter") { return Some(("Jupyter", "ai", "Interactive computing")); }
    if c.contains("tensorboard") { return Some(("TensorBoard", "ai", "ML visualization")); }
    if has_word(&c, "chroma") { return Some(("ChromaDB", "ai", "Vector database")); }
    if c.contains("qdrant") { return Some(("Qdrant", "ai", "Vector search")); }
    if c.contains("open-webui") { return Some(("Open WebUI", "ai", "LLM chat interface")); }
    if c.contains("langflow") { return Some(("Langflow", "ai", "AI workflow builder")); }
    // Web
    if has_word(&c, "next") && (has_word(&c, "dev") || has_word(&c, "start")) { return Some(("Next.js", "web", "React framework")); }
    if has_word(&c, "vite") { return Some(("Vite", "web", "Frontend build tool")); }
    if c.contains("webpack") { return Some(("Webpack", "web", "Module bundler")); }
    if has_word(&c, "astro") { return Some(("Astro", "web", "Web framework")); }
    if c.contains("nuxt") { return Some(("Nuxt", "web", "Vue framework")); }
    if has_word(&c, "remix") { return Some(("Remix", "web", "React framework")); }
    if c.contains("svelte") { return Some(("SvelteKit", "web", "Svelte framework")); }
    if has_word(&c, "angular") { return Some(("Angular", "web", "Angular framework")); }
    // Containers
    if n.contains("docker") || has_word(&c, "docker") { return Some(("Docker", "container", "Container runtime")); }
    if c.contains("containerd") { return Some(("containerd", "container", "Container runtime")); }
    if has_word(&c, "k3s") || c.contains("kube") { return Some(("Kubernetes", "container", "Orchestration")); }
    // Databases
    if n.starts_with("postgres") || n.starts_with("pg_") { return Some(("PostgreSQL", "database", "Relational database")); }
    if n.contains("mysql") { return Some(("MySQL", "database", "Relational database")); }
    if n.starts_with("redis") { return Some(("Redis", "database", "Key-value store")); }
    if n.contains("mongod") || n.contains("mongos") { return Some(("MongoDB", "database", "Document database")); }
    if n == "sqlservr.exe" { return Some(("SQL Server", "database", "Microsoft SQL Server")); }
    // Tunnels
    if n.contains("cloudflared") { return Some(("Cloudflare Tunnel", "tunnel", "Secure tunnel")); }
    if n.contains("ngrok") { return Some(("Ngrok", "tunnel", "Localhost tunnel")); }
    if n.contains("caddy") { return Some(("Caddy", "tunnel", "Web server")); }
    if n.contains("nginx") { return Some(("Nginx", "tunnel", "Web server / proxy")); }
    // Backend
    if n == "w3wp.exe" { return Some(("IIS Worker", "backend", "IIS application pool")); }
    if c.contains("uvicorn") { return Some(("Uvicorn", "backend", "ASGI server")); }
    if has_word(&c, "django") { return Some(("Django", "backend", "Python framework")); }
    if has_word(&c, "flask") { return Some(("Flask", "backend", "Python microframework")); }
    if c.contains("fastapi") { return Some(("FastAPI", "backend", "Python API framework")); }
    if has_word(&c, "rails") { return Some(("Rails", "backend", "Ruby framework")); }
    if has_word(&c, "spring") { return Some(("Spring", "backend", "Java framework")); }
    if n == "node" || n == "node.exe" { return Some(("Node.js", "backend", "JavaScript runtime")); }
    if n == "bun" || n == "bun.exe" { return Some(("Bun", "backend", "JS runtime")); }
    if n == "deno" || n == "deno.exe" { return Some(("Deno", "backend", "JS/TS runtime")); }
    // IDEs & Developer Tools
    if n == "code.exe" || n == "code" || c.contains("vscode") || c.contains("code-server") || c.contains("vscode-server") {
        return Some(("Visual Studio Code", "ide", "VS Code editor & extension host"));
    }
    if n == "cursor.exe" || n == "cursor" {
        return Some(("Cursor IDE", "ide", "AI-first code editor"));
    }
    if n.contains("windsurf") || c.contains("windsurf") {
        return Some(("Windsurf IDE", "ide", "AI-powered developer environment"));
    }
    if n.contains("antigravity") || c.contains("antigravity") {
        return Some(("Antigravity IDE", "ide", "Agentic developer environment"));
    }
    if n == "zed.exe" || n == "zed" {
        return Some(("Zed Editor", "ide", "High-performance code editor"));
    }
    if n.contains("idea64") || n.contains("idea.exe") {
        return Some(("IntelliJ IDEA", "ide", "JetBrains Java/Kotlin IDE"));
    }
    if n.contains("pycharm") {
        return Some(("PyCharm", "ide", "JetBrains Python IDE"));
    }
    if n.contains("webstorm") {
        return Some(("WebStorm", "ide", "JetBrains JavaScript/TypeScript IDE"));
    }
    if n.contains("goland") {
        return Some(("GoLand", "ide", "JetBrains Go IDE"));
    }
    if n.starts_with("rider") {
        return Some(("JetBrains Rider", "ide", "JetBrains .NET IDE"));
    }
    if n.contains("clion") {
        return Some(("CLion", "ide", "JetBrains C/C++ IDE"));
    }
    if n.contains("datagrip") {
        return Some(("DataGrip", "ide", "JetBrains Database IDE"));
    }
    if n.contains("rubymine") {
        return Some(("RubyMine", "ide", "JetBrains Ruby IDE"));
    }
    if n.contains("phpstorm") {
        return Some(("PhpStorm", "ide", "JetBrains PHP IDE"));
    }
    if n.contains("studio64") || n.contains("androidstudio") {
        return Some(("Android Studio", "ide", "Android development IDE"));
    }
    if n.contains("devenv") {
        return Some(("Visual Studio", "ide", "Microsoft Visual Studio IDE"));
    }
    if n.contains("msvsmon") {
        return Some(("VS Remote Debugger", "ide", "Visual Studio remote debugging monitor"));
    }
    if n.contains("sublime_text") {
        return Some(("Sublime Text", "ide", "Sophisticated text editor for code"));
    }
    if n.contains("eclipse") {
        return Some(("Eclipse IDE", "ide", "Eclipse development environment"));
    }
    if n.contains("nvim") || n.contains("vim.exe") {
        return Some(("Neovim / Vim", "ide", "Hyperextensible modal text editor"));
    }
    // Language Servers (LSP)
    if n.contains("tsserver") || c.contains("tsserver.js") || c.contains("typescript-language-server") {
        return Some(("TypeScript Language Server", "ide", "TypeScript / JavaScript LSP daemon"));
    }
    if n.contains("rust-analyzer") || c.contains("rust-analyzer") {
        return Some(("Rust Analyzer", "ide", "Rust language server protocol daemon"));
    }
    if n.contains("gopls") || c.contains("gopls") {
        return Some(("Go Language Server (gopls)", "ide", "Go LSP daemon"));
    }
    if n.contains("pyright") || c.contains("pyright") || c.contains("pylance") {
        return Some(("Pyright / Pylance", "ide", "Python type checker & language server"));
    }
    if n.contains("omnisharp") || c.contains("omnisharp") {
        return Some(("OmniSharp", "ide", "C# / .NET language server"));
    }
    if n.contains("clangd") || c.contains("clangd") {
        return Some(("Clangd", "ide", "C/C++ language server"));
    }
    // Web Browsers
    if n == "msedgewebview2.exe" {
        return Some(("WebView2 Runtime", "other", "Web views embedded in desktop apps"));
    }
    if n == "chrome.exe" || n == "chrome" {
        return Some(("Google Chrome", "browser", "Google Chrome web browser"));
    }
    if n.contains("msedge") {
        return Some(("Microsoft Edge", "browser", "Microsoft Edge web browser"));
    }
    if n.contains("firefox") {
        return Some(("Mozilla Firefox", "browser", "Mozilla Firefox web browser"));
    }
    if n.starts_with("brave") {
        return Some(("Brave Browser", "browser", "Brave privacy web browser"));
    }
    if n == "opera.exe" || n.starts_with("opera_") {
        return Some(("Opera", "browser", "Opera web browser"));
    }
    if n.contains("vivaldi") {
        return Some(("Vivaldi", "browser", "Vivaldi power-user web browser"));
    }
    if n == "arc.exe" {
        return Some(("Arc Browser", "browser", "The Arc web browser"));
    }
    if n == "tor.exe" {
        return Some(("Tor Browser", "browser", "The Tor onion browser"));
    }
    if n.contains("chromium") {
        return Some(("Chromium", "browser", "Open-source Chromium browser"));
    }

    // Games & Gaming Platforms
    if n.contains("steam") || c.contains("steam.exe") {
        return Some(("Steam", "games", "Valve Steam gaming platform & overlay"));
    }
    if n.contains("epicgames") || c.contains("epicgameslauncher") || n.contains("epicwebhelper") {
        return Some(("Epic Games", "games", "Epic Games store & launcher"));
    }
    if n.contains("riotclient") || n.contains("valorant") || n.contains("leagueclient") || n.contains("league of legends") || n == "vgc.exe" {
        return Some(("Riot Games", "games", "Riot Games client, anti-cheat & games"));
    }
    if n.contains("battle.net") || (n == "agent.exe" && c.contains("battle.net")) {
        return Some(("Battle.net", "games", "Blizzard Battle.net launcher"));
    }
    if n.contains("eadesktop") || n.contains("origin.exe") || n.contains("eabackgroundservice") {
        return Some(("EA Desktop", "games", "Electronic Arts gaming client"));
    }
    if n.contains("ubisoftconnect") || n == "upc.exe" {
        return Some(("Ubisoft Connect", "games", "Ubisoft gaming client"));
    }
    if n.contains("galaxyclient") {
        return Some(("GOG Galaxy", "games", "CD Projekt GOG gaming client"));
    }
    if n.contains("roblox") {
        return Some(("Roblox", "games", "Roblox online gaming platform"));
    }
    if n.contains("minecraft") || c.contains("minecraft") {
        return Some(("Minecraft", "games", "Minecraft game client"));
    }
    if n == "cs2.exe" || n == "csgo.exe" {
        return Some(("Counter-Strike", "games", "Valve Counter-Strike 2"));
    }
    if n == "dota2.exe" {
        return Some(("Dota 2", "games", "Valve Dota 2"));
    }
    if n.contains("unitycrashhandler") || n.contains("unityplayer") {
        return Some(("Unity Game", "games", "Unity engine game process"));
    }
    if n.contains("unrealcefsubprocess") || n.ends_with("-shipping.exe") {
        return Some(("Unreal Game", "games", "Unreal Engine game process"));
    }
    if n.contains("genshinimpact") || n.contains("starrail") || n.contains("cyberpunk2077") || n.contains("gta5") || n.contains("r5apex") {
        return Some(("Video Game", "games", "Active 3D video game"));
    }

    // Productivity & Apps
    if n.contains("notion") || c.contains("notion.exe") {
        return Some(("Notion", "productivity", "Connected workspace, notes & docs"));
    }
    if n.contains("slack") || c.contains("slack.exe") {
        return Some(("Slack", "productivity", "Team communication & workspace"));
    }
    if n.contains("discord") || c.contains("discord.exe") {
        return Some(("Discord", "productivity", "Voice, video and text chat platform"));
    }
    if n.contains("obsidian") || c.contains("obsidian.exe") {
        return Some(("Obsidian", "productivity", "Extensible markdown knowledge base"));
    }
    if n.contains("spotify") || c.contains("spotify.exe") {
        return Some(("Spotify", "productivity", "Digital music streaming service"));
    }
    if n.contains("teams") || n.contains("ms-teams") {
        return Some(("Microsoft Teams", "productivity", "Enterprise collaboration & chat"));
    }
    if n.contains("figma") || c.contains("figma.exe") {
        return Some(("Figma", "productivity", "Collaborative UI design tool"));
    }
    if n.starts_with("zoom") {
        return Some(("Zoom", "productivity", "Video meetings & conferencing"));
    }
    if n.contains("telegram") || c.contains("telegram.exe") {
        return Some(("Telegram", "productivity", "Cloud-based messaging app"));
    }
    if n.contains("whatsapp") || c.contains("whatsapp.exe") {
        return Some(("WhatsApp", "productivity", "Messaging and calling app"));
    }

    // System
    if n == "svchost.exe" || n == "svchost" { return Some(("Windows Service Host", "system", "System service container")); }
    if n == "sshd.exe" || n == "sshd" { return Some(("SSH Server", "system", "OpenSSH server")); }
    if n == "wsmprovhost.exe" { return Some(("PowerShell Remoting", "system", "WinRM session host")); }
    if n == "lsass.exe" { return Some(("LSASS", "system", "Security authority")); }
    if n == "system" { return Some(("System", "system", "Windows kernel")); }
    if n == "services.exe" { return Some(("Services", "system", "Service control manager")); }
    if n == "spoolsv.exe" { return Some(("Print Spooler", "system", "Print service")); }
    if n == "wininit.exe" { return Some(("WinInit", "system", "Windows initialization")); }
    if n == "csrss.exe" { return Some(("CSRSS", "system", "Client/Server runtime")); }
    if n == "smss.exe" { return Some(("SMSS", "system", "Session manager")); }
    if n == "searchhost.exe" || n == "searchindexer.exe" { return Some(("Windows Search", "system", "Search indexer")); }
    None
}

/// Bare language runtimes. Checked after the port table, which usually says more.
pub fn match_runtime(name: &str) -> Option<(&'static str, &'static str, &'static str)> {
    let n = name.to_lowercase();
    let n = n.trim_end_matches(".exe");
    match n {
        "java" | "javaw" => Some(("Java", "backend", "Java runtime")),
        "dotnet" => Some((".NET", "backend", ".NET runtime")),
        "ruby" => Some(("Ruby", "backend", "Ruby runtime")),
        "php" | "php-cgi" => Some(("PHP", "backend", "PHP runtime")),
        _ if n.starts_with("python") => Some(("Python", "backend", "Python runtime")),
        _ => None,
    }
}

pub fn derive_project_folder(cwd: &str) -> String {
    if cwd.is_empty() { return String::new(); }
    let cleaned = cwd.replace('\\', "/");
    let parts: Vec<&str> = cleaned.split('/').filter(|s| !s.is_empty()).collect();
    let skip = [
        "users", "user", "personal", "projects", "work", "developer", "repos", "workspace",
        "src", "poc", "development", "dev", "documents", "desktop", "home",
        "appdata", "local", "roaming", "programs", "program files", "program files (x86)",
        "windows", "system32", "syswow64", "temp", "tmp"
    ];
    let meaningful: Vec<&&str> = parts.iter()
        .filter(|p| { let l = p.to_lowercase(); !skip.contains(&l.as_str()) && !l.contains(':') })
        .collect();
    let take = meaningful.len().min(3);
    if take == 0 { return String::new(); }
    meaningful[meaningful.len()-take..].iter().map(|s| **s).collect::<Vec<&str>>().join("/")
}

/// The folder of the script a runtime was started with, for machines that don't report working folders.
/// Empty for relative paths, which say nothing about where the project is.
pub fn script_folder(cmd: &str) -> String {
    const SCRIPTS: [&str; 9] = [".js", ".mjs", ".cjs", ".ts", ".py", ".dll", ".jar", ".rb", ".php"];
    // Text between quotes is one argument; the rest splits at spaces. The first argument is the runtime itself.
    let args = cmd.split('"').enumerate()
        .flat_map(|(i, part)| if i % 2 == 1 { vec![part] } else { part.split_whitespace().collect() });
    let script = args.skip(1).find(|a| {
        let absolute = a.as_bytes().get(1) == Some(&b':');
        let lower = a.to_lowercase();
        absolute && SCRIPTS.iter().any(|ext| lower.ends_with(ext))
    });
    let Some(path) = script else { return String::new() };
    let folder = match path.find("node_modules") {
        Some(i) => &path[..i],
        None => path.rfind(['\\', '/']).map_or("", |i| &path[..i]),
    };
    folder.trim_end_matches(['\\', '/']).to_string()
}

pub fn derive_subprocess_role(name: &str, cmd: &str) -> String {
    let c = cmd.to_lowercase();
    let n = name.to_lowercase();

    // 1. Language servers & development tools
    if n.contains("language_server") || c.contains("language_server") || n.contains("gopls") || n.contains("pyright") || n.contains("rust-analyzer") {
        return "Language Server (LSP Daemon)".to_string();
    }
    if n.contains("ripgrep") || n == "rg.exe" || n == "rg" {
        return "Search Indexer (Ripgrep)".to_string();
    }
    if n == "git.exe" || n == "git" || n.starts_with("git-") {
        return "Git VCS Worker".to_string();
    }

    // IIS names the application pool on the command line: w3wp.exe -ap "Shop" -v ...
    if n == "w3wp.exe" {
        if let Some(pool) = cmd.split("-ap \"").nth(1).and_then(|s| s.split('"').next()) {
            return format!("App pool: {pool}");
        }
    }

    // 2. Chromium / Electron sub-types
    if c.contains("--type=renderer") {
        return "Renderer Process (UI / WebViews)".to_string();
    }
    if c.contains("--type=gpu-process") {
        return "GPU Acceleration Process".to_string();
    }
    if c.contains("--type=utility") {
        if c.contains("network.mojom.networkservice") || c.contains("networkservice") {
            return "Network Service (Sockets & HTTP)".to_string();
        }
        if c.contains("audio.mojom.audioservice") || c.contains("audioservice") {
            return "Audio Engine Service".to_string();
        }
        if c.contains("storage") {
            return "Storage Service (IndexedDB / Cache)".to_string();
        }
        return "Utility Worker Process".to_string();
    }
    if c.contains("--type=crashpad-handler") || c.contains("crashpad") {
        return "Crashpad Crash Reporter".to_string();
    }
    if c.contains("--type=extensionhost") || c.contains("extension-host") || c.contains("extensionhost") {
        return "Extension Host Daemon".to_string();
    }
    if c.contains("--type=zygote") {
        return "Zygote Process Forker".to_string();
    }
    if c.contains("--inspect") || c.contains("--inspect-brk") {
        return "Debugger / Inspector Agent".to_string();
    }

    // 3. Node / JS script entry point
    if n.contains("node") || n.contains("bun") || n.contains("deno") {
        let parts: Vec<&str> = cmd.split_whitespace().collect();
        for p in parts.iter().skip(1) {
            let pl = p.to_lowercase();
            if pl.ends_with(".js") || pl.ends_with(".ts") || pl.ends_with(".mjs") || pl.ends_with(".cjs") {
                let filename = p.replace('\\', "/");
                let base = filename.split('/').last().unwrap_or(p);
                return format!("Script: {}", base);
            }
        }
    }

    // 4. Python script entry point
    if n.contains("python") {
        let parts: Vec<&str> = cmd.split_whitespace().collect();
        for p in parts.iter().skip(1) {
            let pl = p.to_lowercase();
            if pl.ends_with(".py") {
                let filename = p.replace('\\', "/");
                let base = filename.split('/').last().unwrap_or(p);
                return format!("Python: {}", base);
            }
        }
    }

    "Main Application Process".to_string()
}

pub fn is_generic_service(svc: &str) -> bool {
    matches!(
        svc,
        "Node.js"
            | "Bun"
            | "Deno"
            | "Python"
            | "Ruby"
            | "Java"
            | "Go"
            | ".NET"
            | "PHP"
            | "Rust"
            | "HTTP"
            | "HTTPS"
            | "Unknown Service"
    )
}

pub fn derive_app_group(name: &str, service_name: &str, project_folder: &str) -> String {
    // 1. If it's a specific application/IDE/browser/service, group by the service name
    if service_name != "Unknown Service" && !is_generic_service(service_name) {
        return service_name.to_string();
    }
    // 2. If it has a recognized project folder, group by project
    if !project_folder.is_empty() {
        return project_folder.to_string();
    }
    // 3. If service name is known
    if service_name != "Unknown Service" {
        return service_name.to_string();
    }
    // 4. Fallback to clean executable name
    let clean = name.trim_end_matches(".exe").trim_end_matches(".EXE");
    if !clean.is_empty() {
        clean.to_string()
    } else {
        "Other Services".to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn service(name: &str, cmd: &str) -> Option<&'static str> {
        match_service_by_name(name, cmd).map(|m| m.0)
    }

    #[test]
    fn matches_whole_words_only() {
        assert!(has_word(r"node_modules\vite\bin\vite.js", "vite"));
        assert!(!has_word("invite-service", "vite"));
        assert!(!has_word("préviter", "vite"));
    }

    #[test]
    fn does_not_mislabel_lookalikes() {
        assert_eq!(service("SearchHost.exe", "searcharc.exe"), Some("Windows Search"));
        assert_ne!(service("operator.exe", "operator.exe --operation"), Some("Opera"));
        assert_ne!(service("GameInputRedistService.exe", ""), Some("Redis"));
        assert_eq!(derive_subprocess_role("digitizer.exe", ""), "Main Application Process");
        assert_eq!(service("msedgewebview2.exe", ""), Some("WebView2 Runtime"));
    }

    #[test]
    fn finds_projects_from_the_command_line() {
        assert_eq!(script_folder(r#""C:\Program Files\nodejs\node.exe" "D:\apps\shop\server.js" --port 1"#), r"D:\apps\shop");
        assert_eq!(script_folder(r"node D:\apps\shop\node_modules\next\dist\server.js"), r"D:\apps\shop");
        assert_eq!(script_folder(r#""C:\Program Files\nodejs\node.exe" server.js"#), "");
        assert_eq!(script_folder(r"C:\fnm\node.exe backend/dist/src/main.js"), "");
        assert_eq!(script_folder("é.js"), "");
        assert_eq!(derive_subprocess_role("w3wp.exe", r#"w3wp.exe -ap "Shop" -v "v4.0""#), "App pool: Shop");
    }

    #[test]
    fn names_server_software() {
        assert_eq!(service("w3wp.exe", ""), Some("IIS Worker"));
        assert_eq!(service("sqlservr.exe", ""), Some("SQL Server"));
        assert_eq!(match_runtime("python3.12.exe").unwrap().0, "Python");
    }
}
