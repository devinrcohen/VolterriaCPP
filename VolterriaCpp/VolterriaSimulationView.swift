//
//  VolterriaCppSimulationView.swift
//  VolterriaCpp
//
//  Created by Devin R Cohen on 12/4/25.
//

import SwiftUI
import Combine
import Charts

//enum VSpeciesRole: Int {
//    case VSpeciesRolePrey
//    case VSpeciesRolePredator
//}

struct CreatureViewState: Identifiable {
    let id = UUID()
    let x: CGFloat
    let y: CGFloat
    let role: VSpeciesRole
    let alive: Bool
}

struct GrassPatchViewState: Identifiable {
    let id = UUID()
    let x: CGFloat
    let y: CGFloat
    let radius: CGFloat
    let normalizedHealth: CGFloat
}

struct PopulationSample: Identifiable {
    let id = UUID()
    let time: Double
    let prey: Int
    let predator: Int
}

// How swift uses the engine (interfaced with Obj-C, built in C++)
final class VolterriaViewModel: ObservableObject {
    // private let engine = VolterriaEngine()
    private var engine = VolterriaEngine() // changed to var to make it mutable
    
    struct EngineConfig {
        var prey: Int
        var predator: Int
        var width: CGFloat
        var height: CGFloat
    }
//    
    private var config: EngineConfig
    
    @Published var creatures: [CreatureViewState] = [] // needs import Combine
    @Published var grassPatches: [GrassPatchViewState] = []
    @Published var samples: [PopulationSample] = []
    
    private var simTime: Double = 0.0
    private var sampleAccumulator: Double = 0.0
    private let sampleInterval: Double = 0.1
    private let maxSamples: Int = 600
    
    init() {
        engine = VolterriaEngine()
        
        let defaultPrey = Int(engine.defaultPreyPop())
        let defaultPredator = Int(engine.defaultPredatorPop())
        let width = CGFloat(engine.worldWidth())
        let height = CGFloat(engine.worldHeight())
        
        config = EngineConfig(prey: defaultPrey, predator: defaultPredator, width: width, height: height)
        applyConfigToEngine()
        refreshSnapshots()
    }
    
    private func applyConfigToEngine() {
        // Am I or ChatGPT sure about these?
        //engine.SetDefaultPopulation(Int32(config.prey), Int32(config.predator))
        engine.SetDefaultPopulation(Int32(config.prey), Int32(config.predator))
        engine.SetWorldDimensions(Float(config.width), Float(config.height))
    }
    
    private func refreshSnapshots() {
        let snaps = Array(engine.snapshot())
        creatures = snaps.map { snap in
            CreatureViewState(
                x: CGFloat(snap.x),
                y: CGFloat(snap.y),
                role: snap.role,
                alive: snap.alive
            )
        }
        
        let grassSnaps = Array(engine.grassSnapshot())
        grassPatches = grassSnaps.map { g in
                GrassPatchViewState(
                    x: CGFloat(g.x),
                    y: CGFloat(g.y),
                    radius: CGFloat(g.radius),
                    normalizedHealth: CGFloat(g.normalizedHealth)
                )
        }
    }
    
    // Absolute dimensions (may delete)
    var worldXMin: CGFloat {CGFloat(engine.worldXMin())}
    var worldYMin: CGFloat {CGFloat(engine.worldYMin())}
    var worldXMax: CGFloat {CGFloat(engine.worldXMax())}
    var worldYMax: CGFloat {CGFloat(engine.worldYMax())}
    
    // Relative dimensions
    var worldWidth: CGFloat {CGFloat(engine.worldWidth())}
    var worldHeight: CGFloat {CGFloat(engine.worldHeight())}
    
    var defaultPreyPop: Int {Int(engine.defaultPreyPop())}
    var defaultPredatorPop: Int {Int(engine.defaultPredatorPop())}
    
    // Breakout animal count by role
    var preyCount: Int {
        creatures.filter { $0.role == .Prey && $0.alive}.count
    }
    
    var predatorCount: Int {
        creatures.filter { $0.role == .Predator && $0.alive}.count
    }
    
//    private var simTime: Double = 0.0
//    private var sampleAccumulator: Double = 0.0 // previous number of ticks (600 = 10 sec)
//    
//    private let sampleInterval: Double = 0.1 // every x seconds of sim time
//    private let maxSamples: Int = 600 // last N samples (60 sec at 0.1 sec/sample)
    
    func step(dt: Double) {
        engine.step(dt) // advance C++ sim by dt seconds
        let snapsVec = engine.snapshot() // get latest list of creatures from C++
        let snaps = Array(snapsVec)
        // swift array for creatures
        creatures = snaps.map { snap in
            // notice there is no velocity, acceleration, libido, hunger etc.
            // because swift need not know about these. swift only cares about
            // what to draw
            CreatureViewState(
                // field position will be converted to actual view coordinates that iOS can use;
                // makes the sim reusable, so the core is agnostic of phone dimensions
                x: CGFloat(snap.x),
                y: CGFloat(snap.y),
                role: snap.role, // swift needs this to know which color block or which sprite to use
                // even though death will be decided during step, 'alive' is exposed so we can do funky stuff
                // like keep the sprite alive for a bit after it's dead, put a filter over it or fade it out,
                // debug instructions, etc.
                alive: snap.alive
            )
        }
        
        let gsnapsVec = engine.grassSnapshot()
        let gsnaps = Array(gsnapsVec)
        grassPatches = gsnaps.map { g in
            GrassPatchViewState(x: CGFloat(g.x), y: CGFloat(g.y), radius: CGFloat(g.radius), normalizedHealth: CGFloat(g.normalizedHealth))
        }
        
        simTime += dt
        sampleAccumulator += dt
        
        while sampleAccumulator >= sampleInterval {
            sampleAccumulator -= sampleInterval
            let sample = PopulationSample(time: simTime, prey: preyCount, predator: predatorCount)
            samples.append(sample)
            if samples.count > maxSamples {
                // Drop oldest sample so t0 slides forward
                samples.removeFirst(samples.count - maxSamples)
            }
        }
    }
    
    func restart() {
        // Apply latest config to new engine
        applyConfigToEngine()
        //engine = VolterriaEngine()
        engine.ResetSimulation()
        simTime = 0.0
        sampleAccumulator = 0.0
        samples.removeAll()
        
        refreshSnapshots()
        
        // console debug
        print("Current Parameters")
        print("==========================")
        print("max prey pop: \(Int(engine.defaultPreyPop()))")
        print("max predator pop: \(Int(engine.defaultPredatorPop()))")
        print("max width: \(engine.worldWidth())")
        print("max height: \(engine.worldHeight())")
//        let snapsVec = engine.snapshot()
//        let snaps = Array(snapsVec)
//        creatures = snaps.map { snap in
//            CreatureViewState(
//                x: CGFloat(snap.x),
//                y: CGFloat(snap.y),
//                role: snap.role,
//                alive: snap.alive
//            )
//        }
    }
    
    func applySettings(prey: Int, predator: Int, width: CGFloat, height: CGFloat) {
        // Update config
        config.prey = prey
        config.predator = predator
        config.width = width
        config.height = height
        
        // Apply to current engine instance -- comment this out, don't actually do that.
        // applyConfigToEngine()
        // Optionally refresh snapshots immediately to make visuals respond
        // refreshSnapshots()
    }
}

// Main Simulation View
struct VolterriaSimulationView: View {
    // @StateObject - owned reference-type model that lives across redraws
    // and triggers iredraws when it changes (aka lock ticks)
    @StateObject private var model = VolterriaViewModel()
    
    // let - normal Swift value, not reactive
    // cannot be changed; used for constants and things that would
    // never change from runtime from the view's perspective
    private let baseDt = 1.0 / 60.0
    
    // @State - simple value that lives inside the iew and triggers redraws
    // when it changes
    @State private var speed: Double = 10.0
    @State private var isPaused = false
    
    // Settings
    @State private var showSettingsSheet = false
    @State private var showRestartPrompt = false
    
    @State private var settingsPrey: Double = 0
    @State private var settingsPredator: Double = 0
    @State private var settingsWidth: Double = 0
    @State private var settingsHeight: Double = 0
    
    private let timer = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()
    
    var body: some View {
        GeometryReader { geo in
            // Compute field dimensions frmo world aspect ratio
            let fieldWidth = geo.size.width
            //let worldW = max(1.0, model.worldXMax - model.worldXMin)
            //let worldH = max(1.0, model.worldYMax - model.worldYMin)
            //let worldAspectRatio = worldW / worldH
            let worldAspectRatio = model.worldWidth / model.worldHeight
            let fieldHeight = fieldWidth / worldAspectRatio
            
            //let scaleX = fieldWidth / worldW
            let scaleX = fieldWidth / model.worldWidth
            //let scaleY = fieldHeight / worldH
            let scaleY = fieldHeight / model.worldHeight
            let patchScale = min(scaleX, scaleY)
             
            VStack(spacing: 12) {
                // --- Top: field ---
                ZStack {
                    //Color.black.ignoresSafeArea()
                    Color.black
                    
                    // Grass patches
                    ForEach(model.grassPatches) { g in
                        let screenRadius = g.radius * patchScale
                        Circle()
                            .fill(grassColor(for: g.normalizedHealth))
                            .frame(width: screenRadius * 2.0, height: screenRadius * 2.0)
                            .position(
                                x: mapToScreenX(g.x, width: fieldWidth),
                                y: mapToScreenY(g.y, height: fieldHeight)
                            )
                    }
                    
                    // Creatures
                    ForEach(model.creatures) { c in
                        Rectangle()
                            .fill(color(for: c.role))
                            .frame(width: 6, height: 6)
                            .position(
                                x: mapToScreenX(c.x, width: fieldWidth),
                                y: mapToScreenY(c.y, height: fieldHeight)
                            )
                    }
                    //Text("Starting Population: \(model.defaultPreyPop) prey, \(model.defaultPredatorPop) predators")
                }
                .frame(width: fieldWidth, height: fieldHeight)
                //.clipShape(Rectangle())
                
                GeometryReader { bottomGeo in
                    let h = bottomGeo.size.height
                    VStack(spacing: 8){
                        preyChart
                            .frame(height: h * 0.4)
                            .padding(.horizontal)
                        predatorChart
                            .frame(height: h * 0.4)
                            .padding(.horizontal)
                        
                        // Controls
                        controlsView
                            .frame(height: h * 0.2)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }
            }
            .background(Color.black.ignoresSafeArea())
        }
        .onReceive(timer) { _ in
            if isPaused { return }
            
            let k = min(max(1, Int(speed)), 10)
            for _ in 0..<k {
                model.step(dt: baseDt)
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheet(
                prey: $settingsPrey,
                predator: $settingsPredator,
                width: $settingsWidth,
                height: $settingsHeight,
                onCancel: {
                    showSettingsSheet = false
                    isPaused = false
                },
                onApply: {
                    // Push values into the C++ engine
                    model.applySettings(
                        prey: Int(settingsPrey),
                        predator: Int(settingsPredator),
                        width: CGFloat(settingsWidth),
                        height: CGFloat(settingsHeight)
                    )
                    showSettingsSheet = false
                    showRestartPrompt = true
                }
            )
        }
        .alert("Restart simulation?", isPresented: $showRestartPrompt) {
            Button("Restart", role: .destructive) {
                model.restart()
                isPaused = false
            }
            Button("Continue", role: .cancel) {
                isPaused = false
            }
        } message: {
            Text("Do you want to restart the simulation so new settings take full effect?")
        }
    }
    
    // Helpers
    func color(for role: VSpeciesRole) -> Color {
        switch role {
            case .Prey: return .green
            case .Predator: return .red
            @unknown default: return .gray
        }
    }
    
    func grassColor(for normalizedHealth: CGFloat) -> Color {
        // 0 = very dark teal, 1 = bright teal
        let h = max(0.0, min(1.0, normalizedHealth))
        // brightness or opacity to fade as it gets eaten
        return Color(.sRGB, red: 0.0, green: 0.7 * Double(h), blue: 0.7, opacity: 0.2 + 0.6*Double(h))
    }
    
    func mapToScreenX(_ x: CGFloat, width: CGFloat) -> CGFloat {
        let wMin = model.worldXMin
        let wMax = model.worldXMax
        guard wMax > wMin else { return width/2 } // return origin x (halfway through field?) if not specified
        let t = (x - wMin) / (wMax - wMin)
        return t * width
    }
    
    func mapToScreenY(_ y: CGFloat, height: CGFloat) -> CGFloat {
        let wMin = model.worldYMin
        let wMax = model.worldYMax
        guard wMax > wMin else { return height/2 }
        let t = (y - wMin) / (wMax - wMin)
        return (1.0 - t) * height
    }
    
    // MARK: - Chart helpers

    //@ViewBuilder
    private var timeWindow: ClosedRange<Double> {
        let window: Double = 60.0
        let tLast = model.samples.last?.time ?? 0.0
        let tMin = max(tLast - window, 0.0)
        return tMin...(tMin + window)
    }
    
    private var preyChart: some View {
        Chart {
            ForEach(model.samples) { s in
                LineMark(
                    x: .value("Time", s.time),
                    y: .value("Prey", s.prey)
                )
                //.foregroundStyle(by: .value("Species", "Prey"))
                .foregroundStyle(Color.green)
            }
        }
        .chartXScale(domain: timeWindow)
        .chartXAxisLabel("Time (s)")
        .chartYAxisLabel("Prey")
        .chartLegend(.hidden)
    }
    
    private var predatorChart: some View {
        Chart {
            ForEach(model.samples) { s in
                LineMark(
                    x: .value("Time", s.time),
                    y: .value("Predator", s.predator)
                )
                .foregroundStyle(Color.red)
            }
        }
        .chartXScale(domain: timeWindow)
        .chartXAxisLabel("Time (s)")
        .chartYAxisLabel("Predator")
        .chartLegend(.hidden)
    }
    
    private var controlsView: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Speed x\(Int(speed))")
                    .foregroundColor(.white)
                Slider(value: $speed, in: 1...10, step: 1)
            }
            .padding(.horizontal)

            HStack(spacing: 16) {
                Button(isPaused ? "Resume" : "Pause") {
                    isPaused.toggle()
                }
                .buttonStyle(.bordered)
                .tint(isPaused ? .green : .orange)
                
                Button("Restart") {
                    model.restart()
                    if isPaused {
                        isPaused.toggle()
                    }
                }
                .buttonStyle(.bordered)
                .tint(.blue)
                
                Button(action: {
                    isPaused = true
                    
                    // pre-filled sliders
                    settingsPrey = Double(model.defaultPreyPop)
                    settingsPredator = Double(model.defaultPredatorPop)
                    settingsWidth = Double(model.worldXMax - model.worldXMin)
                    settingsHeight = Double(model.worldYMax - model.worldYMin)
                    
                    showSettingsSheet = true
                })
                {
                    Image(systemName: "gear")
                }
                .buttonStyle(.bordered)
                .tint(Color(.systemRed))
            }
        }
    }
}

struct SettingsSheet: View {
    @Binding var prey: Double
    @Binding var predator: Double
    @Binding var width: Double
    @Binding var height: Double
    
    var onCancel: () -> Void
    var onApply: () -> Void
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Populations") {
                    HStack {
                        Text("Prey:")
                        Spacer()
                        Text("\(Int(prey))")
                    }
                    Slider(value: $prey, in: 0...500, step: 10)
                    
                    HStack {
                        Text("Predator:")
                        Spacer()
                        Text("\(Int(predator))")
                    }
                    Slider(value: $predator, in: 0...500, step: 10)
                }
                
                Section("World Size") {
                    HStack {
                        Text("Width")
                        Spacer()
                        Text(String(format: "%.0f", width))
                    }
                    Slider(value: $width, in: 50...1000, step: 10)
                    
                    HStack {
                        Text("Height")
                        Spacer()
                        Text(String(format: "%.0f", height))
                    }
                    Slider(value: $height, in: 50...1000, step: 10)
                }
            }
            .navigationTitle(Text("Simulation Settings"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply", action: onApply)
                }
            }
        }
    }
}
