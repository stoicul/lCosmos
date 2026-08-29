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
        // Web & Frontend Dev
        3000: KnownPortDetail(name: "Next.js / React / Node", category: .web, description: "Common default port for Next.js, Create React App, Grafana, Ruby on Rails"),
        3001: KnownPortDetail(name: "Dev Server (Secondary)", category: .web, description: "Alternative web dev port / Storybook / Node server"),
        3002: KnownPortDetail(name: "Dev Server (Secondary)", category: .web, description: "Alternative web dev port"),
        4200: KnownPortDetail(name: "Angular CLI", category: .web, description: "Default development server for Angular applications"),
        5173: KnownPortDetail(name: "Vite Dev Server", category: .web, description: "Default port for Vite (Vue, React, Svelte, Solid)"),
        5174: KnownPortDetail(name: "Vite Dev Server (Secondary)", category: .web, description: "Alternative port for Vite"),
        8080: KnownPortDetail(name: "HTTP Dev / Web Server", category: .web, description: "Common HTTP web server, Tomcat, Spring Boot, Vue CLI"),
        8000: KnownPortDetail(name: "Python / Django / FastAPI", category: .backend, description: "Default port for Django runserver, Python http.server, Uvicorn"),
        8008: KnownPortDetail(name: "HTTP Alternate", category: .web, description: "Alternative HTTP server port"),
        8888: KnownPortDetail(name: "Jupyter Notebook / Web", category: .web, description: "Jupyter Notebook or MAMP local web server"),
        9000: KnownPortDetail(name: "SonarQube / PHP-FPM / MinIO", category: .backend, description: "SonarQube dashboard or PHP-FPM / MinIO"),
        4321: KnownPortDetail(name: "Astro Dev Server", category: .web, description: "Default development server for Astro web framework"),
        6006: KnownPortDetail(name: "Storybook / TensorBoard", category: .web, description: "Component UI workshop or TensorBoard"),

        // Backend & API
        4000: KnownPortDetail(name: "Phoenix / GraphQL / Jekyll", category: .backend, description: "Elixir Phoenix, Apollo GraphQL server, or Jekyll"),
        5000: KnownPortDetail(name: "Flask / AirPlay Receiver", category: .backend, description: "Python Flask default or macOS AirPlay Receiver"),
        5001: KnownPortDetail(name: "Flask / Backend Alt", category: .backend, description: "Flask alternative dev server or Synology DSM"),
        5005: KnownPortDetail(name: "Rasa / Java Debugger", category: .backend, description: "Rasa AI server or JVM remote debug port"),
        8081: KnownPortDetail(name: "React Native Metro / Spring", category: .backend, description: "React Native Metro bundler or secondary Spring Boot"),
        8088: KnownPortDetail(name: "Backend Service / Ngrok", category: .backend, description: "Alternative HTTP backend service or Ngrok inspection"),
        8090: KnownPortDetail(name: "Backend Service", category: .backend, description: "Alternative HTTP backend service / Confluence"),

        // Databases & Caches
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

        // 1. Check process name / command line keywords first for accurate dev recognition
        if lowerCmd.contains("next") || lowerCmd.contains("vite") || lowerCmd.contains("webpack") || lowerCmd.contains("astro") || lowerCmd.contains("nuxt") || lowerCmd.contains("remix") || lowerCmd.contains("svelte") {
            let tool = if lowerCmd.contains("next") { "Next.js" }
                else if lowerCmd.contains("vite") { "Vite Dev Server" }
                else if lowerCmd.contains("astro") { "Astro Dev Server" }
                else if lowerCmd.contains("nuxt") { "Nuxt.js" }
                else if lowerCmd.contains("remix") { "Remix App" }
                else { "Frontend Dev Server" }
            return (tool, .web, "Local frontend application dev server")
        }

        if lowerName.contains("docker") || lowerCmd.contains("docker") || lowerName.contains("orbstack") || lowerCmd.contains("orbstack") || lowerName.contains("containerd") || lowerName.contains("k3s") || lowerName.contains("kube") {
            let containerTool = if lowerName.contains("orbstack") || lowerCmd.contains("orbstack") { "OrbStack" }
                else if lowerName.contains("docker") || lowerCmd.contains("docker") { "Docker Container" }
                else { "Kubernetes / Container" }
            return (containerTool, .container, "Virtualization or containerized service port forwarding")
        }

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

        // 2. Check Port Registry
        if let known = portMap[port] {
            return (known.name, known.category, known.description)
        }

        // 3. Fallback for system processes
        let systemNames = ["controlcenter", "launchd", "rapportd", "sharingd", "systemmanager", "identityservicesd", "mdnsresponder"]
        if systemNames.contains(where: { lowerName.contains($0) }) {
            return (processName, .system, "macOS system daemon")
        }

        return (processName.isEmpty ? "Unknown" : processName, .other, "Local process listening on port \(port)")
    }
}
