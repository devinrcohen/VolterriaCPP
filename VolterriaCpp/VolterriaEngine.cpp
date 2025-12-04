// VolterriaEngine.cpp
#include "VolterriaEngine.hpp"

// You’ll adapt these calls to whatever Field actually exposes.
VolterriaEngine::VolterriaEngine()
    : field_{} // maybe pass Settings, etc.
{
    // TODO: initialize grass, population, etc. as needed
}

void VolterriaEngine::stepWithDeltaTime(double dt) {
    field_.step(static_cast<float>(dt)); // or however your Field steps
}

std::vector<VCreatureSnapshot> VolterriaEngine::snapshot() const {
    std::vector<VCreatureSnapshot> out;
    const auto& creatures = field_.creatures(); // adjust to your API

    out.reserve(creatures.size());
    for (auto const& c : creatures) {
        VCreatureSnapshot s;
        s.x = c.position().x;
        s.y = c.position().y;
        s.role = (c.species() == SpeciesRole::Prey)
               ? VSpeciesRole::Prey
               : VSpeciesRole::Predator;
        s.alive = c.isAlive();
        out.push_back(s);
    }
    return out;
}

std::vector<VGrassPatchSnapshot> VolterriaEngine::grassSnapshot() const {
    std::vector<VGrassPatchSnapshot> out;
    const auto& patches = field_.grassPatches(); // adjust to your API

    out.reserve(patches.size());
    for (auto const& p : patches) {
        VGrassPatchSnapshot s;
        s.x = p.position().x;
        s.y = p.position().y;
        s.radius = p.radius();
        s.normalizedHealth = p.healthNormalized();
        out.push_back(s);
    }
    return out;
}

void VolterriaEngine::setDefaultPopulation(int prey, int pred) {
    field_.resetPopulation(prey, pred); // you’ll hook this to whatever you have
}

float VolterriaEngine::worldXMin() const { return field_.worldXMin(); }
float VolterriaEngine::worldXMax() const { return field_.worldXMax(); }
float VolterriaEngine::worldYMin() const { return field_.worldYMin(); }
float VolterriaEngine::worldYMax() const { return field_.worldYMax(); }
