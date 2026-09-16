use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet, VecDeque};
use std::process::Command;
use std::sync::Mutex;
use std::time::Instant;
use sysinfo::System;

#[cfg(windows)]
use std::os::windows::process::CommandExt;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x08000000;

fn silent_cmd(program: &str) -> Command {
    let mut cmd = Command::new(program);
    #[cfg(windows)]
    cmd.creation_flags(CREATE_NO_WINDOW);
    cmd
}

// ─── Data Models ───────────────────────────────────────

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PortProcess {
    pub id: String,
    pub port: u16,
    pub pid: u32,
    pub process_name: String,
    pub service_name: String,
    pub category: String,
    pub description: String,
    pub cpu: f32,
    pub memory: u64,
    pub cwd: String,
    pub cmd: String,
    pub exe_path: String,
    pub avg_cpu: Option<f64>,
    pub avg_memory: Option<u64>,
    pub peak_cpu: Option<f64>,
    pub peak_memory: Option<u64>,
    pub composite_score: Option<f64>,
    pub sample_count: Option<usize>,
    pub subprocess_role: String,
    pub app_group: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChartPoint {
    pub cpu: f32,
    pub memory: u64,
    pub seconds_ago: f64,
}

// ─── History Tracker ───────────────────────────────────

struct MetricSample {
    timestamp: Instant,
    cpu: f32,
    memory: u64,
}

struct HistoryTracker {
    history: HashMap<u32, VecDeque<MetricSample>>,
}

impl HistoryTracker {
    fn new() -> Self { Self { history: HashMap::new() } }

    fn record(&mut self, pid: u32, cpu: f32, memory: u64) {
        let samples = self.history.entry(pid).or_default();
        let now = Instant::now();
        samples.push_back(MetricSample { timestamp: now, cpu, memory });
        while let Some(front) = samples.front() {
            if now.duration_since(front.timestamp).as_secs() > 7200 { samples.pop_front(); }
            else { break; }
        }
    }

    fn get_metrics(&self, pid: u32, window_secs: u64) -> Option<(f64, u64, f64, u64, f64, usize)> {
        let samples = self.history.get(&pid)?;
        let now = Instant::now();
        let filtered: Vec<&MetricSample> = samples.iter()
            .filter(|s| now.duration_since(s.timestamp).as_secs() <= window_secs)
            .collect();
        if filtered.is_empty() { return None; }
        let count = filtered.len() as f64;
        let avg_cpu = filtered.iter().map(|s| s.cpu as f64).sum::<f64>() / count;
        let avg_mem = (filtered.iter().map(|s| s.memory).sum::<u64>() as f64 / count) as u64;
        let peak_cpu = filtered.iter().map(|s| s.cpu as f64).fold(0.0f64, f64::max);
        let peak_mem = filtered.iter().map(|s| s.memory).max().unwrap_or(0);
        let avg_mb = avg_mem as f64 / 1_048_576.0;
        let peak_mb = peak_mem as f64 / 1_048_576.0;
        let score = (avg_mb * 1.0) + (avg_cpu * 25.0) + (peak_mb * 0.2) + (peak_cpu * 5.0);
        Some((avg_cpu, avg_mem, peak_cpu, peak_mem, score, filtered.len()))
    }

    fn get_chart_data(&self, pid: u32, window_secs: u64) -> Vec<ChartPoint> {
        let Some(samples) = self.history.get(&pid) else { return Vec::new() };
        let now = Instant::now();
        samples.iter()
            .filter(|s| now.duration_since(s.timestamp).as_secs() <= window_secs)
            .map(|s| ChartPoint {
                cpu: s.cpu,
                memory: s.memory,
                seconds_ago: now.duration_since(s.timestamp).as_secs_f64(),
            })
            .collect()
    }

    fn prune_dead(&mut self, active: &HashSet<u32>) {
        self.history.retain(|pid, _| active.contains(pid));
    }
}

// ─── Managed State ─────────────────────────────────────

pub struct AppState {
    system: Mutex<System>,
    history: Mutex<HistoryTracker>,
}

// ─── Known Ports ───────────────────────────────────────

fn get_known_port(port: u16) -> Option<(&'static str, &'static str, &'static str)> {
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
        3389 => Some(("RDP", "system", "Remote desktop protocol")),
        5353 => Some(("mDNS", "system", "Multicast DNS")),
        _ => None,
    }
}

fn match_service_by_name(name: &str, cmd: &str) -> Option<(&'static str, &'static str, &'static str)> {
    let n = name.to_lowercase();
    let c = cmd.to_lowercase();
    // AI
    if n.contains("ollama") || c.contains("ollama") { return Some(("Ollama", "ai", "Local LLM server")); }
    if n.contains("lmstudio") || c.contains("lm-studio") { return Some(("LM Studio", "ai", "Local LLM studio")); }
    if c.contains("comfyui") { return Some(("ComfyUI", "ai", "SD node editor")); }
    if c.contains("stable-diffusion") || c.contains("automatic1111") { return Some(("Stable Diffusion", "ai", "Image generation")); }
    if c.contains("llama-server") || c.contains("llama.cpp") { return Some(("llama.cpp", "ai", "LLM inference")); }
    if c.contains("vllm") { return Some(("vLLM", "ai", "LLM serving")); }
    if c.contains("whisper") { return Some(("Whisper", "ai", "Speech recognition")); }
    if c.contains("jupyter") { return Some(("Jupyter", "ai", "Interactive computing")); }
    if c.contains("tensorboard") { return Some(("TensorBoard", "ai", "ML visualization")); }
    if c.contains("chroma") { return Some(("ChromaDB", "ai", "Vector database")); }
    if c.contains("qdrant") { return Some(("Qdrant", "ai", "Vector search")); }
    if c.contains("open-webui") { return Some(("Open WebUI", "ai", "LLM chat interface")); }
    if c.contains("langflow") { return Some(("Langflow", "ai", "AI workflow builder")); }
    // Web
    if c.contains("next") && (c.contains("dev") || c.contains("start")) { return Some(("Next.js", "web", "React framework")); }
    if c.contains("vite") { return Some(("Vite", "web", "Frontend build tool")); }
    if c.contains("webpack") { return Some(("Webpack", "web", "Module bundler")); }
    if c.contains("astro") { return Some(("Astro", "web", "Web framework")); }
    if c.contains("nuxt") { return Some(("Nuxt", "web", "Vue framework")); }
    if c.contains("remix") { return Some(("Remix", "web", "React framework")); }
    if c.contains("svelte") { return Some(("SvelteKit", "web", "Svelte framework")); }
    if c.contains("angular") { return Some(("Angular", "web", "Angular framework")); }
    // Containers
    if n.contains("docker") || c.contains("docker") { return Some(("Docker", "container", "Container runtime")); }
    if c.contains("containerd") { return Some(("containerd", "container", "Container runtime")); }
    if c.contains("k3s") || c.contains("kube") { return Some(("Kubernetes", "container", "Orchestration")); }
    // Databases
    if n.contains("postgres") || n.contains("pg_") { return Some(("PostgreSQL", "database", "Relational database")); }
    if n.contains("mysql") { return Some(("MySQL", "database", "Relational database")); }
    if n.contains("redis") { return Some(("Redis", "database", "Key-value store")); }
    if n.contains("mongod") || n.contains("mongos") { return Some(("MongoDB", "database", "Document database")); }
    // Tunnels
    if n.contains("cloudflared") { return Some(("Cloudflare Tunnel", "tunnel", "Secure tunnel")); }
    if n.contains("ngrok") { return Some(("Ngrok", "tunnel", "Localhost tunnel")); }
    if n.contains("caddy") { return Some(("Caddy", "tunnel", "Web server")); }
    if n.contains("nginx") { return Some(("Nginx", "tunnel", "Web server / proxy")); }
    // Backend
    if c.contains("uvicorn") { return Some(("Uvicorn", "backend", "ASGI server")); }
    if c.contains("django") { return Some(("Django", "backend", "Python framework")); }
    if c.contains("flask") { return Some(("Flask", "backend", "Python microframework")); }
    if c.contains("fastapi") { return Some(("FastAPI", "backend", "Python API framework")); }
    if c.contains("rails") { return Some(("Rails", "backend", "Ruby framework")); }
    if c.contains("spring") { return Some(("Spring", "backend", "Java framework")); }
    if n == "node" || n == "node.exe" { return Some(("Node.js", "backend", "JavaScript runtime")); }
    if n == "bun" || n == "bun.exe" { return Some(("Bun", "backend", "JS runtime")); }
    if n == "deno" || n == "deno.exe" { return Some(("Deno", "backend", "JS/TS runtime")); }
    // IDEs & Developer Tools
    if n == "code.exe" || n == "code" || c.contains("vscode") || c.contains("code-server") || c.contains("vscode-server") {
        return Some(("Visual Studio Code", "ide", "VS Code editor & extension host"));
    }
    if n.contains("cursor") || c.contains("cursor") {
        return Some(("Cursor IDE", "ide", "AI-first code editor"));
    }
    if n.contains("windsurf") || c.contains("windsurf") {
        return Some(("Windsurf IDE", "ide", "AI-powered developer environment"));
    }
    if n.contains("antigravity") || c.contains("antigravity") {
        return Some(("Antigravity IDE", "ide", "Agentic developer environment"));
    }
    if n.contains("zed") || c.contains("zed.exe") {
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
    if n.contains("rider") {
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
    if n.contains("chrome") || c.contains("chrome.exe") {
        return Some(("Google Chrome", "browser", "Google Chrome web browser"));
    }
    if n.contains("msedge") || n.contains("edge.exe") || c.contains("msedge") {
        return Some(("Microsoft Edge", "browser", "Microsoft Edge web browser"));
    }
    if n.contains("firefox") || c.contains("firefox") {
        return Some(("Mozilla Firefox", "browser", "Mozilla Firefox web browser"));
    }
    if n.contains("brave") || c.contains("brave") {
        return Some(("Brave Browser", "browser", "Brave privacy web browser"));
    }
    if n.contains("opera") || c.contains("opera") {
        return Some(("Opera", "browser", "Opera web browser"));
    }
    if n.contains("vivaldi") || c.contains("vivaldi") {
        return Some(("Vivaldi", "browser", "Vivaldi power-user web browser"));
    }
    if n.contains("arc.exe") || c.contains("arc.exe") {
        return Some(("Arc Browser", "browser", "The Arc web browser"));
    }
    if n.contains("tor.exe") || c.contains("tor.exe") {
        return Some(("Tor Browser", "browser", "The Tor onion browser"));
    }
    if n.contains("chromium") || c.contains("chromium") {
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
    if n.contains("zoom") || c.contains("zoom.exe") {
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

fn derive_project_folder(cwd: &str) -> String {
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

fn derive_subprocess_role(name: &str, cmd: &str) -> String {
    let c = cmd.to_lowercase();
    let n = name.to_lowercase();

    // 1. Language servers & development tools
    if n.contains("language_server") || c.contains("language_server") || n.contains("gopls") || n.contains("pyright") || n.contains("rust-analyzer") {
        return "Language Server (LSP Daemon)".to_string();
    }
    if n.contains("ripgrep") || n == "rg.exe" || n == "rg" {
        return "Search Indexer (Ripgrep)".to_string();
    }
    if n.contains("git") || c.contains("git.exe") {
        return "Git VCS Worker".to_string();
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

fn is_generic_service(svc: &str) -> bool {
    matches!(
        svc,
        "Node.js"
            | "Bun"
            | "Deno"
            | "Python"
            | "Ruby"
            | "Java"
            | "Go"
            | "Rust"
            | "HTTP"
            | "HTTPS"
            | "Unknown Service"
    )
}

fn derive_app_group(name: &str, service_name: &str, project_folder: &str) -> String {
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

// ─── Commands ──────────────────────────────────────────

#[tauri::command]
fn scan_ports(state: tauri::State<'_, AppState>, window_minutes: Option<u32>) -> Vec<PortProcess> {
    let mut sys = state.system.lock().unwrap();
    sys.refresh_processes(sysinfo::ProcessesToUpdate::All, true);

    let output = match silent_cmd("netstat").args(["-ano"]).output() {
        Ok(o) => o, Err(_) => return Vec::new(),
    };
    let stdout = String::from_utf8_lossy(&output.stdout);
    let mut results = Vec::new();
    let mut seen_entries: HashSet<String> = HashSet::new();
    let mut listening_pids: HashSet<u32> = HashSet::new();
    let mut active_pids: HashSet<u32> = HashSet::new();
    let mut pid_sockets: HashMap<u32, Vec<u16>> = HashMap::new();
    let window_secs = (window_minutes.unwrap_or(60) as u64) * 60;

    // 1. First Pass: Parse netstat for listening ports and active sockets
    for line in stdout.lines() {
        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() < 4 { continue; }

        let is_tcp = parts[0].eq_ignore_ascii_case("TCP");
        let is_udp = parts[0].eq_ignore_ascii_case("UDP");
        if !is_tcp && !is_udp { continue; }

        let port = match parts[1].split(':').last().and_then(|s| s.parse::<u16>().ok()) {
            Some(p) => p, None => continue,
        };

        let pid = if is_tcp && parts.len() >= 5 {
            parts[4].parse::<u32>().ok()
        } else if is_udp {
            parts.last().and_then(|s| s.parse::<u32>().ok())
        } else {
            None
        };

        let pid = match pid {
            Some(p) if p > 0 => p,
            _ => continue,
        };

        pid_sockets.entry(pid).or_default().push(port);

        // If TCP LISTENING: this is a primary server listening port
        if is_tcp && line.contains("LISTENING") {
            let entry_key = format!("{}:{}", pid, port);
            if !seen_entries.insert(entry_key.clone()) { continue; }
            listening_pids.insert(pid);
            active_pids.insert(pid);

            let (name, cpu, memory, cwd_raw, cmd_joined, exe) =
                if let Some(proc) = sys.process(sysinfo::Pid::from_u32(pid)) {
                    (proc.name().to_string_lossy().into_owned(), proc.cpu_usage(), proc.memory(),
                     proc.cwd().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default(),
                     proc.cmd().iter().map(|s| s.to_string_lossy().into_owned()).collect::<Vec<_>>().join(" "),
                     proc.exe().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default())
                } else { ("Unknown".into(), 0.0, 0, String::new(), String::new(), String::new()) };

            { let mut hist = state.history.lock().unwrap(); hist.record(pid, cpu, memory); }

            let (svc, cat, desc) = match_service_by_name(&name, &cmd_joined)
                .or_else(|| get_known_port(port))
                .unwrap_or(("Unknown Service", "other", "Unrecognized service"));

            let project = derive_project_folder(&cwd_raw);
            let display = if !project.is_empty() && is_generic_service(svc) { project.clone() } else { name.clone() };

            let metrics = { state.history.lock().unwrap().get_metrics(pid, window_secs) };
            let (avg_cpu, avg_memory, peak_cpu, peak_memory, composite_score, sample_count) =
                metrics.map(|(ac, am, pc, pm, cs, sc)| (Some(ac), Some(am), Some(pc), Some(pm), Some(cs), Some(sc)))
                       .unwrap_or((None, None, None, None, None, None));

            let role = derive_subprocess_role(&name, &cmd_joined);
            let group = derive_app_group(&name, svc, &project);

            results.push(PortProcess {
                id: entry_key, port, pid,
                process_name: display, service_name: svc.to_string(),
                category: cat.to_string(), description: desc.to_string(),
                cpu, memory, cwd: cwd_raw, cmd: cmd_joined, exe_path: exe,
                avg_cpu, avg_memory, peak_cpu, peak_memory, composite_score, sample_count,
                subprocess_role: role,
                app_group: group,
            });
        }
    }

    // 2. Second Pass: Inspect running processes for recognized apps (Browsers, Games, Productivity, IDEs, etc.)
    for (sys_pid, proc) in sys.processes() {
        let pid = sys_pid.as_u32();
        if pid == 0 { continue; }
        if listening_pids.contains(&pid) { continue; }

        let name = proc.name().to_string_lossy().into_owned();
        let cmd_joined = proc.cmd().iter().map(|s| s.to_string_lossy().into_owned()).collect::<Vec<_>>().join(" ");

        let service_match = match_service_by_name(&name, &cmd_joined);
        let has_sockets = pid_sockets.contains_key(&pid);

        // Include if recognized app (browser, games, productivity, ide, ai, etc.) OR active network sockets
        let (svc, cat, desc) = match service_match {
            Some((s, c, d)) => {
                if c == "system" && !has_sockets { continue; }
                (s, c, d)
            },
            None => {
                if !has_sockets || name.to_lowercase().contains("svchost") { continue; }
                ("Network Client", "other", "Active Network Application")
            }
        };

        let port: u16 = 0;
        let entry_key = format!("{}:{}", pid, port);
        if !seen_entries.insert(entry_key.clone()) { continue; }

        active_pids.insert(pid);
        let cpu = proc.cpu_usage();
        let memory = proc.memory();
        let cwd_raw = proc.cwd().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();
        let exe = proc.exe().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();

        { let mut hist = state.history.lock().unwrap(); hist.record(pid, cpu, memory); }

        let project = derive_project_folder(&cwd_raw);
        let display = if !project.is_empty() && is_generic_service(svc) { project.clone() } else { name.clone() };

        let metrics = { state.history.lock().unwrap().get_metrics(pid, window_secs) };
        let (avg_cpu, avg_memory, peak_cpu, peak_memory, composite_score, sample_count) =
            metrics.map(|(ac, am, pc, pm, cs, sc)| (Some(ac), Some(am), Some(pc), Some(pm), Some(cs), Some(sc)))
                   .unwrap_or((None, None, None, None, None, None));

        let role = derive_subprocess_role(&name, &cmd_joined);
        let group = derive_app_group(&name, svc, &project);

        results.push(PortProcess {
            id: entry_key, port, pid,
            process_name: display, service_name: svc.to_string(),
            category: cat.to_string(), description: desc.to_string(),
            cpu, memory, cwd: cwd_raw, cmd: cmd_joined, exe_path: exe,
            avg_cpu, avg_memory, peak_cpu, peak_memory, composite_score, sample_count,
            subprocess_role: role,
            app_group: group,
        });
    }

    // Prune dead PIDs from history
    { state.history.lock().unwrap().prune_dead(&active_pids); }

    // Sort: listening ports first (by port), then apps by memory descending
    results.sort_by(|a, b| {
        match (a.port > 0, b.port > 0) {
            (true, true) => a.port.cmp(&b.port),
            (true, false) => std::cmp::Ordering::Less,
            (false, true) => std::cmp::Ordering::Greater,
            (false, false) => b.memory.cmp(&a.memory),
        }
    });

    results
}

#[tauri::command]
fn get_chart_data(state: tauri::State<'_, AppState>, pid: u32, window_secs: Option<u64>) -> Vec<ChartPoint> {
    let hist = state.history.lock().unwrap();
    hist.get_chart_data(pid, window_secs.unwrap_or(300))
}

#[tauri::command]
fn kill_process(pid: u32) -> Result<String, String> {
    let s = silent_cmd("taskkill").args(["/PID", &pid.to_string()]).status().map_err(|e| e.to_string())?;
    if s.success() { Ok("Process terminated".into()) } else { Err(format!("Failed to stop PID {}", pid)) }
}

#[tauri::command]
fn kill_process_force(pid: u32) -> Result<String, String> {
    let s = silent_cmd("taskkill").args(["/F", "/PID", &pid.to_string()]).status().map_err(|e| e.to_string())?;
    if s.success() { Ok("Process force-killed".into()) } else { Err(format!("Failed to kill PID {}", pid)) }
}

#[tauri::command]
fn kill_process_tree(pid: u32) -> Result<String, String> {
    let s = silent_cmd("taskkill").args(["/F", "/T", "/PID", &pid.to_string()]).status().map_err(|e| e.to_string())?;
    if s.success() { Ok("Process tree terminated".into()) } else { Err(format!("Failed to kill tree PID {}", pid)) }
}

#[tauri::command]
fn open_in_explorer(path: String) -> Result<(), String> {
    silent_cmd("explorer").arg(&path).spawn().map_err(|e| e.to_string())?; Ok(())
}

#[tauri::command]
fn open_in_browser(url: String) -> Result<(), String> {
    silent_cmd("cmd").args(["/C", "start", "", &url]).spawn().map_err(|e| e.to_string())?; Ok(())
}

// ─── Entry Point ───────────────────────────────────────

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let mut sys = System::new_all();
    sys.refresh_all();
    tauri::Builder::default()
        .plugin(tauri_plugin_shell::init())
        .manage(AppState {
            system: Mutex::new(sys),
            history: Mutex::new(HistoryTracker::new()),
        })
        .setup(|app| {
            use tauri::Manager;
            if let Some(icon) = app.default_window_icon() {
                let _ = tauri::tray::TrayIconBuilder::new()
                    .icon(icon.clone())
                    .tooltip("LocalCosmos: Port & Process Inspector")
                    .on_tray_icon_event(|tray, event| {
                        if let tauri::tray::TrayIconEvent::Click {
                            button: tauri::tray::MouseButton::Left,
                            button_state: tauri::tray::MouseButtonState::Up,
                            ..
                        } = event {
                            let handle = tray.app_handle();
                            if let Some(window) = handle.get_webview_window("main") {
                                let _ = window.show();
                                let _ = window.unminimize();
                                let _ = window.set_focus();
                            }
                        }
                    })
                    .build(app);
            }
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            scan_ports, get_chart_data,
            kill_process, kill_process_force, kill_process_tree,
            open_in_explorer, open_in_browser
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
