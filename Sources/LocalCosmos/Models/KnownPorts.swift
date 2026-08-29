import Foundation

public struct KnownPortDetail {
    public let name: String
    public let category: ServiceCategory
    public let description: String
    public let defaultProtocol: String

    public init(name: String, category: ServiceCategory, description: String, defaultProtocol: String = "http") {
        self.name = name
        self.category = category
        self.description = description
        self.defaultProtocol = defaultProtocol
    }
}

public enum KnownPortsRegistry {
    public static let portMap: [Int: KnownPortDetail] = [
        // AI & Machine Learning Services
        11434: KnownPortDetail(name: "Ollama LLM Server", category: .ai, description: "Local LLM inference server (Llama 3, Mistral, Gemma, DeepSeek)"),
        1234: KnownPortDetail(name: "LM Studio Server", category: .ai, description: "LM Studio local OpenAI-compatible inference server"),
        8188: KnownPortDetail(name: "ComfyUI", category: .ai, description: "Generative AI node-based diffusion workflow engine"),
        7860: KnownPortDetail(name: "Gradio / Stable Diffusion", category: .ai, description: "Gradio WebUI, Automatic1111, Text-Generation-WebUI"),
        7861: KnownPortDetail(name: "Gradio / SD Forge (Alt)", category: .ai, description: "Secondary Gradio interface or Stable Diffusion Forge"),
        6333: KnownPortDetail(name: "Qdrant Vector DB (HTTP)", category: .ai, description: "Vector database for AI embeddings and RAG search"),
        6334: KnownPortDetail(name: "Qdrant Vector DB (gRPC)", category: .ai, description: "High-performance gRPC vector database endpoint", defaultProtocol: "grpc"),
        19530: KnownPortDetail(name: "Milvus Vector Database", category: .ai, description: "Distributed vector database for AI similarity search", defaultProtocol: "tcp"),
        1337: KnownPortDetail(name: "Jan AI / Local LLM", category: .ai, description: "Jan.ai local conversational AI assistant"),
        8080: KnownPortDetail(name: "HTTP Dev / Web / LocalAI", category: .web, description: "Common HTTP web server, LocalAI, Spring Boot"),
        5005: KnownPortDetail(name: "Rasa / Langflow / Debugger", category: .backend, description: "Rasa conversational AI or Langflow endpoint"),

        // Web & Frontend Dev
        3000: KnownPortDetail(name: "Next.js / React / Node", category: .web, description: "Common default port for Next.js, Create React App, Open WebUI"),
        3001: KnownPortDetail(name: "Dev Server (Secondary)", category: .web, description: "Alternative web dev port / Storybook / Flowise"),
        3002: KnownPortDetail(name: "Dev Server (Secondary)", category: .web, description: "Alternative web dev port"),
        4200: KnownPortDetail(name: "Angular CLI", category: .web, description: "Default development server for Angular applications"),
        5173: KnownPortDetail(name: "Vite Dev Server", category: .web, description: "Default port for Vite (Vue, React, Svelte, Solid)"),
        5174: KnownPortDetail(name: "Vite Dev Server (Secondary)", category: .web, description: "Alternative port for Vite"),
        8000: KnownPortDetail(name: "Python / Django / FastAPI", category: .backend, description: "Default port for Django, FastAPI, vLLM, ChromaDB"),
        8008: KnownPortDetail(name: "HTTP Alternate", category: .web, description: "Alternative HTTP server port"),
        8888: KnownPortDetail(name: "Jupyter Notebook / Web", category: .ai, description: "Jupyter Notebook / AI data science environment"),
        9000: KnownPortDetail(name: "SonarQube / PHP-FPM / MinIO", category: .backend, description: "SonarQube dashboard or PHP-FPM / MinIO"),
        4321: KnownPortDetail(name: "Astro Dev Server", category: .web, description: "Default development server for Astro web framework"),
        6006: KnownPortDetail(name: "Storybook / TensorBoard", category: .ai, description: "Component UI workshop or ML TensorBoard dashboard"),

        // Backend & API
        4000: KnownPortDetail(name: "Phoenix / GraphQL / Jekyll", category: .backend, description: "Elixir Phoenix, Apollo GraphQL server, or Jekyll"),
        5000: KnownPortDetail(name: "Flask / AirPlay Receiver", category: .backend, description: "Python Flask default or macOS AirPlay Receiver"),
        5001: KnownPortDetail(name: "Flask / KoboldAI (Alt)", category: .backend, description: "Flask alternative dev server or KoboldCPP"),
        8081: KnownPortDetail(name: "React Native Metro / Spring", category: .backend, description: "React Native Metro bundler or secondary Spring Boot"),
        8088: KnownPortDetail(name: "Backend Service / Ngrok", category: .backend, description: "Alternative HTTP backend service or Ngrok inspection"),
        8090: KnownPortDetail(name: "Backend Service", category: .backend, description: "Alternative HTTP backend service / Confluence"),

        // Databases & Caches & Vectors
        5432: KnownPortDetail(name: "PostgreSQL Database", category: .database, description: "Default port for PostgreSQL relational database server", defaultProtocol: "tcp"),
        5433: KnownPortDetail(name: "PostgreSQL (Secondary)", category: .database, description: "Secondary PostgreSQL database instance", defaultProtocol: "tcp"),
        3306: KnownPortDetail(name: "MySQL / MariaDB Database", category: .database, description: "Default port for MySQL / MariaDB server", defaultProtocol: "tcp"),
        33060: KnownPortDetail(name: "MySQL X Protocol", category: .database, description: "MySQL Shell and modern client protocol", defaultProtocol: "tcp"),
        6379: KnownPortDetail(name: "Redis Cache Server", category: .database, description: "In-memory key-value database & message broker", defaultProtocol: "tcp"),
        6380: KnownPortDetail(name: "Redis TLS / Secondary", category: .database, description: "Secondary or TLS-encrypted Redis server", defaultProtocol: "tcp"),
        27017: KnownPortDetail(name: "MongoDB Server", category: .database, description: "Default port for MongoDB document database", defaultProtocol: "tcp"),
        27018: KnownPortDetail(name: "MongoDB Shard", category: .database, description: "MongoDB shard server instance", defaultProtocol: "tcp"),
        9200: KnownPortDetail(name: "Elasticsearch", category: .database, description: "Elasticsearch REST API endpoint"),
        9300: KnownPortDetail(name: "Elasticsearch Node", category: .database, description: "Elasticsearch internal node communication", defaultProtocol: "tcp"),
        11211: KnownPortDetail(name: "Memcached", category: .database, description: "High-performance distributed memory object caching", defaultProtocol: "tcp"),
        8529: KnownPortDetail(name: "ArangoDB", category: .database, description: "Multi-model database web interface & API"),
        7474: KnownPortDetail(name: "Neo4j Graph Database", category: .database, description: "Neo4j Browser & HTTP API"),
        7687: KnownPortDetail(name: "Neo4j Bolt Protocol", category: .database, description: "Neo4j binary Bolt protocol", defaultProtocol: "bolt"),
        9042: KnownPortDetail(name: "Apache Cassandra", category: .database, description: "Cassandra Native Transport port", defaultProtocol: "tcp"),
        8086: KnownPortDetail(name: "InfluxDB", category: .database, description: "InfluxDB Time Series database API"),
        2379: KnownPortDetail(name: "etcd Client", category: .database, description: "etcd distributed key-value store client port", defaultProtocol: "tcp"),

        // Containers & Cloud & Orchestration
        2375: KnownPortDetail(name: "Docker Engine (Unencrypted)", category: .container, description: "Docker daemon REST API endpoint", defaultProtocol: "tcp"),
        2376: KnownPortDetail(name: "Docker Engine (TLS)", category: .container, description: "Secure Docker daemon REST API", defaultProtocol: "tcp"),
        6443: KnownPortDetail(name: "Kubernetes API Server", category: .container, description: "Default control plane API endpoint for K8s", defaultProtocol: "https"),
        8443: KnownPortDetail(name: "Kubernetes / Minikube", category: .container, description: "HTTPS alternative or Minikube dashboard", defaultProtocol: "https"),
        10250: KnownPortDetail(name: "Kubelet API", category: .container, description: "Kubernetes node agent API", defaultProtocol: "https"),
        9090: KnownPortDetail(name: "Prometheus Metrics Server", category: .container, description: "Prometheus monitoring and time-series metrics UI"),
        9093: KnownPortDetail(name: "Prometheus Alertmanager", category: .container, description: "Prometheus alert routing and handling"),
        3100: KnownPortDetail(name: "Grafana Loki", category: .container, description: "Log aggregation system endpoint"),

        // Tunnels, Proxies & Web Servers
        80: KnownPortDetail(name: "HTTP Web Server", category: .tunnel, description: "Standard World Wide Web HTTP server (Nginx/Apache/Caddy)"),
        443: KnownPortDetail(name: "HTTPS Web Server", category: .tunnel, description: "Standard Secure HTTP server with TLS/SSL", defaultProtocol: "https"),
        8082: KnownPortDetail(name: "Proxy / Gateway", category: .tunnel, description: "API gateway or proxy service"),
        4040: KnownPortDetail(name: "Ngrok Web UI", category: .tunnel, description: "Ngrok tunnel inspector dashboard"),
        7000: KnownPortDetail(name: "AirPlay Mirroring / Caddy", category: .system, description: "macOS AirPlay or custom web server"),
        1080: KnownPortDetail(name: "SOCKS Proxy / MailDev", category: .tunnel, description: "SOCKS5 proxy server or MailDev UI"),
        1025: KnownPortDetail(name: "MailHog / Local SMTP", category: .backend, description: "Local development SMTP email capture server", defaultProtocol: "smtp"),
        8025: KnownPortDetail(name: "MailHog Web UI", category: .web, description: "MailHog browser interface for captured emails"),

        // System & Apple Services
        22: KnownPortDetail(name: "SSH Server", category: .system, description: "Secure Shell remote login daemon", defaultProtocol: "ssh"),
        53: KnownPortDetail(name: "DNS Resolver", category: .system, description: "Domain Name System daemon / mDNSResponder", defaultProtocol: "udp"),
        67: KnownPortDetail(name: "DHCP Server", category: .system, description: "Dynamic Host Configuration Protocol daemon", defaultProtocol: "udp"),
        68: KnownPortDetail(name: "DHCP Client", category: .system, description: "DHCP client daemon", defaultProtocol: "udp"),
        123: KnownPortDetail(name: "NTP Time Sync", category: .system, description: "Network Time Protocol daemon", defaultProtocol: "udp"),
        500: KnownPortDetail(name: "IPsec IKE", category: .system, description: "Internet Key Exchange for VPN", defaultProtocol: "udp"),
        548: KnownPortDetail(name: "AFP File Sharing", category: .system, description: "Apple Filing Protocol", defaultProtocol: "afp"),
        631: KnownPortDetail(name: "CUPS Printing System", category: .system, description: "Common Unix Printing System web interface"),
        3689: KnownPortDetail(name: "DAAP (Apple Music / iTunes)", category: .system, description: "Digital Audio Access Protocol music sharing"),
        5353: KnownPortDetail(name: "mDNS / Bonjour", category: .system, description: "Multicast DNS discovery / Apple Bonjour", defaultProtocol: "udp")
    ]

    public static func matchService(port: Int, processName: String, commandLine: String) -> (name: String, category: ServiceCategory, description: String) {
        let lowerName = processName.lowercased()
        let lowerCmd = commandLine.lowercased()

        // 1. AI & Machine Learning Models detection (high priority)
        if lowerName.contains("ollama") || lowerCmd.contains("ollama") {
            return ("Ollama LLM Engine", .ai, "Local LLM runner serving models via REST API")
        }
        if lowerName.contains("lmstudio") || lowerCmd.contains("lm studio") || lowerCmd.contains("lms") {
            return ("LM Studio Server", .ai, "Local LLM runner with OpenAI-compatible API")
        }
        if lowerName.contains("comfyui") || lowerCmd.contains("comfyui") || lowerCmd.contains("main.py --listen") && lowerCmd.contains("comfy") {
            return ("ComfyUI", .ai, "Generative AI diffusion graph workstation")
        }
        if lowerCmd.contains("stable-diffusion") || lowerCmd.contains("automatic1111") || lowerCmd.contains("webui.sh") || lowerCmd.contains("forge") && lowerCmd.contains("webui") {
            return ("Stable Diffusion WebUI", .ai, "Image generation model web server")
        }
        if lowerName.contains("llama-server") || lowerCmd.contains("llama-server") || lowerCmd.contains("llama.cpp") {
            return ("llama.cpp Server", .ai, "High-performance C++ LLM inference engine")
        }
        if lowerCmd.contains("vllm") || lowerName.contains("vllm") {
            return ("vLLM Inference Server", .ai, "High-throughput LLM serving engine")
        }
        if lowerCmd.contains("mlx_lm") || lowerCmd.contains("mlx-lm") || lowerCmd.contains("mlx.server") {
            return ("Apple MLX LLM Server", .ai, "Apple Silicon native MLX model inference engine")
        }
        if lowerCmd.contains("chroma") || lowerName.contains("chroma") {
            return ("ChromaDB Vector DB", .ai, "AI vector database for document embeddings")
        }
        if lowerName.contains("qdrant") || lowerCmd.contains("qdrant") {
            return ("Qdrant Vector DB", .ai, "Vector search engine for embeddings and RAG")
        }
        if lowerCmd.contains("open-webui") || lowerCmd.contains("open_webui") {
            return ("Open WebUI", .ai, "User interface for local and cloud LLMs")
        }
        if lowerCmd.contains("langflow") || lowerCmd.contains("flowise") {
            return ("Langflow / Flowise", .ai, "Visual AI agent and RAG workflow builder")
        }
        if lowerCmd.contains("whisper") || lowerCmd.contains("faster-whisper") {
            return ("Whisper AI Audio Server", .ai, "Local speech-to-text transcription engine")
        }
        if lowerCmd.contains("tensorboard") {
            return ("TensorBoard", .ai, "Machine learning experiment visualizer")
        }
        if lowerCmd.contains("jupyter") {
            return ("Jupyter Notebook", .ai, "AI / Data science interactive notebook")
        }

        // 2. Web & Frontend Dev
        if lowerCmd.contains("next") || lowerCmd.contains("vite") || lowerCmd.contains("webpack") || lowerCmd.contains("astro") || lowerCmd.contains("nuxt") || lowerCmd.contains("remix") || lowerCmd.contains("svelte") {
            let tool = if lowerCmd.contains("next") { "Next.js" }
                else if lowerCmd.contains("vite") { "Vite Dev Server" }
                else if lowerCmd.contains("astro") { "Astro Dev Server" }
                else if lowerCmd.contains("nuxt") { "Nuxt.js" }
                else if lowerCmd.contains("remix") { "Remix App" }
                else { "Frontend Dev Server" }
            return (tool, .web, "Local frontend application dev server")
        }

        // 3. Containers & Virtualization
        if lowerName.contains("docker") || lowerCmd.contains("docker") || lowerName.contains("orbstack") || lowerCmd.contains("orbstack") || lowerName.contains("containerd") || lowerName.contains("k3s") || lowerName.contains("kube") {
            let containerTool = if lowerName.contains("orbstack") || lowerCmd.contains("orbstack") { "OrbStack" }
                else if lowerName.contains("docker") || lowerCmd.contains("docker") { "Docker Container" }
                else { "Kubernetes / Container" }
            return (containerTool, .container, "Virtualization or containerized service port forwarding")
        }

        // 4. Databases
        if lowerName.contains("postgres") || lowerCmd.contains("postgres") {
            return ("PostgreSQL Server", .database, "PostgreSQL database server")
        }
        if lowerName.contains("mysql") || lowerCmd.contains("mysqld") || lowerName.contains("mariadb") {
            return ("MySQL / MariaDB", .database, "MySQL database server")
        }
        if lowerName.contains("redis") || lowerCmd.contains("redis-server") {
            return ("Redis Server", .database, "In-memory database and caching service")
        }
        if lowerName.contains("mongod") || lowerCmd.contains("mongodb") {
            return ("MongoDB Server", .database, "NoSQL document database server")
        }

        // 5. Tunnels & Proxies
        if lowerName.contains("cloudflared") || lowerCmd.contains("cloudflared") {
            return ("Cloudflare Tunnel", .tunnel, "Secure Cloudflare tunnel connection")
        }
        if lowerName.contains("ngrok") || lowerCmd.contains("ngrok") {
            return ("ngrok Tunnel", .tunnel, "Public secure tunneling endpoint")
        }
        if lowerName.contains("caddy") || lowerCmd.contains("caddy") {
            return ("Caddy Web Server", .tunnel, "Modern HTTPS reverse proxy & web server")
        }
        if lowerName.contains("nginx") || lowerCmd.contains("nginx") {
            return ("Nginx Reverse Proxy", .tunnel, "High performance web server & reverse proxy")
        }

        // 6. Backend runtimes & frameworks
        if lowerName.contains("python") || lowerCmd.contains("uvicorn") || lowerCmd.contains("gunicorn") || lowerCmd.contains("fastapi") || lowerCmd.contains("django") || lowerCmd.contains("flask") {
            let pyName = if lowerCmd.contains("uvicorn") { "FastAPI / Uvicorn" }
                else if lowerCmd.contains("django") || lowerCmd.contains("manage.py") { "Django Server" }
                else if lowerCmd.contains("flask") { "Flask App" }
                else { "Python Web Server" }
            return (pyName, .backend, "Python backend application")
        }

        if lowerName.contains("node") || lowerName.contains("bun") || lowerName.contains("deno") {
            let runtime = if lowerName.contains("bun") { "Bun Service" } else if lowerName.contains("deno") { "Deno Service" } else { "Node.js Service" }
            return (runtime, .backend, "JavaScript / TypeScript runtime backend server")
        }

        if lowerName.contains("ruby") || lowerCmd.contains("rails") || lowerCmd.contains("puma") {
            return ("Ruby on Rails / Puma", .backend, "Ruby web application server")
        }

        if lowerName.contains("java") || lowerCmd.contains("spring") {
            return ("Java / Spring Boot", .backend, "JVM backend microservice")
        }

        if lowerName.contains("go") || lowerCmd.contains("go-build") {
            return ("Go Application", .backend, "Compiled Golang web/API server")
        }

        if lowerName.contains("cargo") || lowerCmd.contains("target/debug") {
            return ("Rust Application", .backend, "Rust HTTP server")
        }

        // 7. Check Port Registry Lookup
        if let known = portMap[port] {
            return (known.name, known.category, known.description)
        }

        // 8. Fallback for system daemons
        let systemNames = ["controlcenter", "launchd", "rapportd", "sharingd", "systemmanager", "identityservicesd", "mdnsresponder"]
        if systemNames.contains(where: { lowerName.contains($0) }) {
            return (processName, .system, "macOS system daemon")
        }

        return (processName.isEmpty ? "Unknown" : processName, .other, "Local process listening on port \(port)")
    }
}
