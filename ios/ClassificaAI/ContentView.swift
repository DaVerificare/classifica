import SwiftUI

// Classifica AI per iOS: stessa app Android.
// 12 classifiche, filtri globali, ricerca con classifica pertinente in cima,
// aggiornamento online ogni 48 ore dallo stesso file GitHub.

struct AiTool: Codable, Identifiable {
    let id: String
    let name: String
    let maker: String
    let tagline: String
    let description: String
    let costTier: String
    let priceDetails: String
    let registrationRequired: Bool
    let gdprStatus: String
    let platformSupport: String
    let isOpenSource: Bool
    let hasApi: Bool
    let hasToolIntegrations: Bool
    let worksOffline: Bool
}

struct Ranking: Codable {
    let aiId: String
    let domain: String
    let score: Int
    let previousScore: Int
    let why: String
    let pros: String
    let cons: String
}

struct SeedData: Codable {
    let tools: [AiTool]
    let rankings: [Ranking]
}

struct RemotePayload: Codable {
    struct RemoteTool: Codable {
        let id: String
        let name: String
        let maker: String?
        let tagline: String?
        let simpleDescription: String?
        let costTier: String?
        let priceDetails: String?
        let registrationRequired: Bool?
        let gdprStatus: String?
        let platformSupport: String?
        let isOpenSource: Bool?
        let hasApi: Bool?
        let hasToolIntegrations: Bool?
        let worksOffline: Bool?
    }
    struct RemoteRanking: Codable {
        let aiId: String
        let domain: String
        let score: Int
        let previousScore: Int?
        let whyInRanking: String?
        let prosSummary: String?
        let consSummary: String?
    }
    let version: Int?
    let updatedAtLabel: String?
    let summary: String?
    let tools: [RemoteTool]?
    let rankings: [RemoteRanking]?
}

let domains: [(id: String, label: String, sub: String, icon: String)] = [
    ("SCRITTURA", "Scrittura", "Testi, email, articoli e riassunti", "✍️"),
    ("IMMAGINI", "Immagini", "Foto, loghi, copertine e disegni", "🖼️"),
    ("VIDEO", "Video", "Clip brevi, animazioni e montaggio", "🎬"),
    ("PROGRAMMAZIONE", "Programmazione", "Codice, siti web e automazioni", "💻"),
    ("PRIVACY", "Privacy", "Tutela dei dati e conformità GDPR", "🔒"),
    ("USO_LOCALE_OFFLINE", "Uso locale / offline", "Sul tuo computer, senza cloud", "📴"),
    ("AUDIO_MUSICA", "Audio e Musica", "Voci naturali, podcast e canzoni", "🎵"),
    ("PRODUTTIVITA", "Produttività", "PDF, riunioni, note e tabelle", "⚡"),
    ("RICERCA", "Ricerca", "Risposte con fonti web aggiornate", "🔎"),
    ("TRADUZIONE_LINGUE", "Traduzione e Lingue", "Traduzioni fedeli e pronuncia naturale", "🌍"),
    ("ANALISI_DATI", "Analisi Dati", "Excel, CSV e grafici semplici", "📊"),
    ("AUTOMAZIONE_WORKFLOW", "Automazione e Workflow", "Collega app ed email senza codice", "🤖"),
]

@MainActor
final class Store: ObservableObject {
    @Published var tools: [String: AiTool] = [:]
    @Published var rankings: [Ranking] = []
    @Published var summary: String?

    init() {
        if let url = Bundle.main.url(forResource: "data", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let seed = try? JSONDecoder().decode(SeedData.self, from: data) {
            tools = Dictionary(uniqueKeysWithValues: seed.tools.map { ($0.id, $0) })
            rankings = seed.rankings
        }
        Task { await refreshOnline() }
    }

    func refreshOnline() async {
        let urlString = "https://raw.githubusercontent.com/DaVerificare/classifica/main/classifica-updates.json"
        guard let url = URL(string: urlString),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let payload = try? JSONDecoder().decode(RemotePayload.self, from: data)
        else { return }
        for t in payload.tools ?? [] {
            tools[t.id] = AiTool(
                id: t.id, name: t.name, maker: t.maker ?? "", tagline: t.tagline ?? "",
                description: t.simpleDescription ?? t.tagline ?? "",
                costTier: t.costTier ?? "FREEMIUM", priceDetails: t.priceDetails ?? "",
                registrationRequired: t.registrationRequired ?? true,
                gdprStatus: t.gdprStatus ?? "PARZIALE",
                platformSupport: t.platformSupport ?? "SOLO_WEB",
                isOpenSource: t.isOpenSource ?? false, hasApi: t.hasApi ?? false,
                hasToolIntegrations: t.hasToolIntegrations ?? false,
                worksOffline: t.worksOffline ?? false)
        }
        for r in payload.rankings ?? [] {
            let entry = Ranking(aiId: r.aiId, domain: r.domain, score: r.score,
                                previousScore: r.previousScore ?? r.score,
                                why: r.whyInRanking ?? "", pros: r.prosSummary ?? "",
                                cons: r.consSummary ?? "")
            if let i = rankings.firstIndex(where: { $0.aiId == r.aiId && $0.domain == r.domain }) {
                rankings[i] = entry
            } else {
                rankings.append(entry)
            }
        }
        summary = payload.summary
    }
}

struct ContentView: View {
    @StateObject private var store = Store()
    @State private var query = ""
    @State private var onlyFree = false
    @State private var onlyOpenSource = false
    @State private var onlyApi = false
    @State private var onlyOffline = false
    @State private var showFilters = false
    @State private var selected: (tool: AiTool, ranking: Ranking)?

    private func passes(_ tool: AiTool) -> Bool {
        if onlyFree && tool.costTier != "GRATUITA_100" { return false }
        if onlyOpenSource && !tool.isOpenSource { return false }
        if onlyApi && !tool.hasApi { return false }
        if onlyOffline && !tool.worksOffline { return false }
        return true
    }

    private func items(domain: String) -> [(tool: AiTool, ranking: Ranking)] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return store.rankings
            .filter { $0.domain == domain }
            .compactMap { r in store.tools[r.aiId].map { (tool: $0, ranking: r) } }
            .filter { passes($0.tool) }
            .filter { q.isEmpty || $0.tool.name.lowercased().contains(q)
                || $0.tool.maker.lowercased().contains(q)
                || $0.tool.tagline.lowercased().contains(q)
                || $0.ranking.why.lowercased().contains(q) }
            .sorted { $0.ranking.score > $1.ranking.score }
    }

    private var orderedDomains: [(id: String, label: String, sub: String, icon: String)] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return domains }
        let tokens = q.split(separator: " ").map(String.init).filter { $0.count > 2 }
        return domains.enumerated().sorted { a, b in
            func relevance(_ d: (id: String, label: String, sub: String, icon: String)) -> Int {
                var s = 0
                let head = (d.label + " " + d.sub).lowercased()
                if head.contains(q) { s += 1000 }
                s += tokens.filter { head.contains($0) }.count * 200
                for item in items(domain: d.id) {
                    if item.tool.name.lowercased().contains(q) { s += 120 }
                    if item.tool.tagline.lowercased().contains(q) { s += 40 }
                }
                return s
            }
            let ra = relevance(a.element), rb = relevance(b.element)
            return ra == rb ? a.offset < b.offset : ra > rb
        }.map { $0.element }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 18) {
                    header
                    if let summary = store.summary {
                        Text("📡 \(summary)")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                    }
                    ForEach(orderedDomains, id: \.id) { domain in
                        let list = items(domain: domain.id)
                        if !list.isEmpty {
                            section(domain: domain, list: list)
                        }
                    }
                }
                .padding()
            }
            .background(LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.22),
                                                Color(red: 0.04, green: 0.05, blue: 0.13)],
                                       startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea())
            .navigationTitle("Classifica AI")
            .searchable(text: $query, prompt: "Cerca video, tradurre, Claude…")
            .toolbar {
                Button { showFilters.toggle() } label: {
                    Label("Filtri", systemImage: "line.3.horizontal.decrease.circle")
                }
            }
            .sheet(isPresented: $showFilters) { filtersSheet }
            .sheet(item: Binding(get: { selected.map { SelectedItem(tool: $0.tool, ranking: $0.ranking) } },
                                 set: { _ in selected = nil })) { item in
                detail(tool: item.tool, ranking: item.ranking)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("🏆").font(.system(size: 54))
            Text("Le migliori AI, classificate davvero.")
                .font(.title.bold()).multilineTextAlignment(.center)
            Text("\(store.tools.count) AI · \(store.rankings.count) posizioni · aggiornata ogni 48 ore")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    private func section(domain: (id: String, label: String, sub: String, icon: String),
                         list: [(tool: AiTool, ranking: Ranking)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(domain.icon) \(domain.label)").font(.title3.bold())
            Text(domain.sub).font(.caption).foregroundStyle(.secondary)
            ForEach(Array(list.enumerated()), id: \.element.tool.id) { index, item in
                Button { selected = item } label: {
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(.headline)
                            .frame(width: 32, height: 32)
                            .background(medalColor(index), in: Circle())
                            .foregroundStyle(.black)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.tool.name).font(.headline).foregroundStyle(.primary)
                            Text(item.tool.tagline).font(.caption)
                                .foregroundStyle(.secondary).lineLimit(2)
                                .multilineTextAlignment(.leading)
                            ProgressView(value: Double(item.ranking.score), total: 100)
                                .tint(Color(red: 0.91, green: 0.72, blue: 0.29))
                        }
                        Text("\(item.ranking.score)")
                            .font(.title3.bold())
                            .foregroundStyle(index == 0 ? Color(red: 0.91, green: 0.72, blue: 0.29) : .primary)
                    }
                    .padding()
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func medalColor(_ index: Int) -> Color {
        switch index {
        case 0: return Color(red: 0.91, green: 0.72, blue: 0.29)
        case 1: return Color(red: 0.84, green: 0.86, blue: 0.90)
        case 2: return Color(red: 0.80, green: 0.54, blue: 0.31)
        default: return .white.opacity(0.25)
        }
    }

    private var filtersSheet: some View {
        NavigationStack {
            Form {
                Toggle("100% Gratuita", isOn: $onlyFree)
                Toggle("Open source", isOn: $onlyOpenSource)
                Toggle("Con API", isOn: $onlyApi)
                Toggle("Funziona offline", isOn: $onlyOffline)
            }
            .navigationTitle("Filtri")
            .toolbar {
                Button("Fatto") { showFilters = false }
            }
        }
        .presentationDetents([.medium])
    }

    private func detail(tool: AiTool, ranking: Ranking) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tool.tagline).font(.headline)
                    Text(tool.description)
                    Divider()
                    Label("Punteggio \(ranking.score)/100", systemImage: "star.fill")
                    Text(ranking.why)
                    if !ranking.pros.isEmpty { Text("✅ \(ranking.pros)") }
                    if !ranking.cons.isEmpty { Text("⚠️ \(ranking.cons)") }
                    Divider()
                    Text("Prezzo: \(tool.priceDetails)")
                    Text("Produttore: \(tool.maker)")
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(tool.name)
        }
        .presentationDetents([.medium, .large])
    }
}

struct SelectedItem: Identifiable {
    let tool: AiTool
    let ranking: Ranking
    var id: String { tool.id + ranking.domain }
}
