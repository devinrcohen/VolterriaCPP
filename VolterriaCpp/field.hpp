//
//  field.hpp
//  Volterria
//
//  Created by Devin R Cohen on 12/1/25.
//

#pragma once

// Field: owns the collection of Creatures and implements the
// interaction rules (predator eats prey, mating, etc.).
// This is the main entry point that your Swift / Obj-C bridge will
// talk to: create a Field, call step(), then call snapshot().

#include <vector>
#include <random>

#include "constants.hpp"
#include "settings.hpp"
#include "creature.hpp"

// POD snapshot used for bridging out to Swift / C++.
struct GrassPatch
{
    Vec2 center;
    float radius = 0.0f;
    float health = 0.0f;
    float max_health = 10.0f;
    
    void update(float dt, float regrow_rate)
    {
        health += regrow_rate * dt;
        if (health > max_health) health = max_health;
    }
    
    float healthNormalized() const
    {
        //return max_health > 0.0f ? (health / max_health) : 0.0f;
        if (max_health <= 0.0f) return 0.0f;
        float h = health/max_health;
        if (h < 0.0f) h = 0.0f;
        if (h > 1.0f) h = 1.0f;
        return h;
    }
    
    bool contains(const Vec2& p) const
    {
        Vec2 d = p - center;
        return (d.x*d.x + d.y*d.y) <= radius * radius; // distance-from-center^2 <= grass radius^2
    }
};

struct CreatureState
{
    float        x;
    float        y;
    SpeciesRole  role;
    bool         alive;
};

class Field
{
public:
    explicit Field(const Settings& settings);
    void ResetFromSettings();
    // Advance the simulation by dt seconds.
    void step(float dt);

    // Lightweight snapshot used by the UI layer. This intentionally
    // returns a POD-only copy so it is easy to bridge into Swift.
    std::vector<CreatureState> snapshot() const;

    const Settings&                settings()  const noexcept { return settings_;  }
    const std::vector<Creature>&   creatures() const noexcept { return creatures_; }
    const std::vector<GrassPatch>& grassPatches() const noexcept { return grassPatches_; }
    
    // Public settings-setters (lol that won't confuse anyone)
    void SetNumPrey(int);
    void SetNumPred(int);
    void SetPreyMaxAge(float);
    void SetPredMaxAge(float);
    void SetFieldDimensions(float, float);
    void SetFieldWidth(float);
    void SetFieldHeight(float);
    
private:
    Settings settings_;
    std::vector<Creature> creatures_;
    std::vector<GrassPatch> grassPatches_;
    std::mt19937 rng_;
    std::uniform_real_distribution<float> x_dist_;
    std::uniform_real_distribution<float> y_dist_;
    std::uniform_real_distribution<float> v_dist_;

    void initializeCreatures();
    void handleGrass(float dt);
    void handleInteractions();
    void initializeGrass();
};


