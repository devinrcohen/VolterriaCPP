//
//  field.cpp
//  Volterria
//
//  Created by Devin R Cohen on 12/1/25.
//

#include "field.hpp"

#include <algorithm>
#include <cmath>

namespace
{
    float distanceSquared(const Vec2& a, const Vec2& b)
    {
        const float dx = a.x - b.x;
        const float dy = a.y - b.y;
        return dx * dx + dy * dy;
    }
}

Field::Field(const Settings& settings)
    : settings_(settings),
      rng_(std::random_device{}()),
      x_dist_(settings_.x_min, settings_.x_max),
      y_dist_(settings_.y_min, settings_.y_max),
      v_dist_(-settings_.vmax, settings_.vmax)
{
    initializeCreatures();
    initializeGrass();
}

void Field::ResetFromSettings()
{
    creatures_.clear();
    grassPatches_.clear();
    x_dist_ = std::uniform_real_distribution<float>(settings_.x_min, settings_.x_max);
    y_dist_ = std::uniform_real_distribution<float>(settings_.y_min, settings_.y_max);
    v_dist_ = std::uniform_real_distribution<float>(-settings_.vmax, settings_.vmax);
    // reset internal time, counters, etc.
    //  time_ = 0.0f; // not (yet) a thing
    initializeCreatures();
    initializeGrass();
}

void Field::initializeCreatures()
{
    creatures_.clear();
    creatures_.reserve((settings_.numprey + settings_.numpred) * 4.0); // preallocate for higher population

    // Spawn prey.
    for (std::size_t i = 0; i < settings_.numprey; ++i)
    {
        Vec2 pos{x_dist_(rng_), y_dist_(rng_)};
        Vec2 vel{v_dist_(rng_), v_dist_(rng_)};
        creatures_.emplace_back(settings_, SpeciesRole::Prey, pos, vel);
    }

    // Spawn predators.
    for (std::size_t i = 0; i < settings_.numpred; ++i)
    {
        Vec2 pos{x_dist_(rng_), y_dist_(rng_)};
        Vec2 vel{v_dist_(rng_), v_dist_(rng_)};
        creatures_.emplace_back(settings_, SpeciesRole::Predator, pos, vel);
    }
}

void Field::step(float dt)
{
    // Update all existing creatures.
    for (Creature& c : creatures_)
    {
        c.update(dt, settings_);
    }
    
    handleGrass(dt);
    // Apply interactions: eating, mating, and pruning of dead creatures.
    handleInteractions();

    // Remove any creatures that were killed this frame.
    creatures_.erase(
        std::remove_if(creatures_.begin(), creatures_.end(),
                       [](const Creature& c) { return !c.isAlive(); }),
        creatures_.end());
}

void Field::handleInteractions()
{
    const float interaction_radius2 = settings_.interaction_radius * settings_.interaction_radius;

    std::vector<Creature> newborns;
    newborns.reserve(creatures_.size() / 4); // rough guess

    const std::size_t n = creatures_.size();
    for (std::size_t i = 0; i < n; ++i)
    {
        Creature& a = creatures_[i];
        if (!a.isAlive()) continue;

        for (std::size_t j = i + 1; j < n; ++j)
        {
            Creature& b = creatures_[j];
            if (!b.isAlive()) continue;

            const float dist2 = distanceSquared(a.position(), b.position());
            if (dist2 > interaction_radius2)
                continue;

            // Predator / prey interaction.
            if (a.species() != b.species())
            {
                Creature* predator = nullptr;
                Creature* prey     = nullptr;

                if (a.species() == SpeciesRole::Predator)
                {
                    predator = &a;
                    prey     = &b;
                }
                else
                {
                    predator = &b;
                    prey     = &a;
                }

                if (!predator || !prey || !prey->isAlive())
                    continue;

                // Simple rule: predator eats prey if its fullness is below the
                // configured threshold.
                if (predator->hunger() <= settings_.pred_hunger_threshold)
                {
                    predator->onEat(settings_);
                    prey->kill();
                }
            }
            else
            {
                // Same species: check for mating.
                Creature& c1 = a;
                Creature& c2 = b;

                if (!c1.isAlive() || !c2.isAlive())
                    continue;

                const bool is_prey = (c1.species() == SpeciesRole::Prey);

                const float libido_threshold =
                    is_prey ? settings_.prey_libido_threshold
                            : settings_.pred_libido_threshold;

                if (c1.libido() >= libido_threshold &&
                    c2.libido() >= libido_threshold)
                {
                    // Spawn a child at the midpoint of the parents' positions.
                    Vec2 child_pos{
                        0.5f * (c1.position().x + c2.position().x),
                        0.5f * (c1.position().y + c2.position().y)
                    };
                    Vec2 child_vel{
                        v_dist_(rng_),
                        v_dist_(rng_)
                    };

                    newborns.emplace_back(
                        settings_,
                        c1.species(),
                        child_pos,
                        child_vel
                    );

                    c1.onMate(settings_);
                    c2.onMate(settings_);
                }
            }
        }
    }

    // Append any newborn creatures after all pairwise checks.
    for (Creature& c : newborns)
    {
        creatures_.push_back(std::move(c));
    }
}

std::vector<CreatureState> Field::snapshot() const
{
    std::vector<CreatureState> out;
    out.reserve(creatures_.size());

    for (const Creature& c : creatures_)
    {
        CreatureState s;
        s.x     = c.position().x;
        s.y     = c.position().y;
        s.role  = c.species();
        s.alive = c.isAlive();
        out.push_back(s);
    }

    return out;
}

void Field::initializeGrass()
{
    grassPatches_.clear();
    
    const int rows = settings_.grass_patch_rows;
    const int cols = settings_.grass_patch_cols;
    
    const float wx_min = settings_.x_min;
    const float wx_max = settings_.x_max;
    const float wy_min = settings_.y_min;
    const float wy_max = settings_.y_max;
    
    const float cell_w = (wx_max - wx_min) / static_cast<float>(cols);
    const float cell_h = (wy_max - wy_min) / static_cast<float>(rows);
    const float r = settings_.grass_radius_frac * std::min(cell_w, cell_h); // radius is based on smaller of height and width
    
    for (int ry = 0; ry < rows; ++ry)
    {
        for(int cx = 0; cx < cols; ++cx)
        {
            GrassPatch g;
            g.center = Vec2{
                wx_min + (cx + 0.5f) * cell_w,
                wy_min + (ry + 0.5f) * cell_h
            };
            g.radius = r;
            g.max_health = settings_.grass_max_health;
            g.health = g.max_health;
            grassPatches_.push_back(g);
        }
    }
}

void Field::handleGrass(float dt)
{
    // Regrow all patches
    for (GrassPatch& g : grassPatches_)
    {
        g.update(dt, settings_.grass_regrow_rate);
    }
    
//    const int maxBitesPerPatch = 1;
//    // Let hungry prey eat
//    for (GrassPatch& g : grass_patches_) {
//            if (g.health <= 0.0f) continue;
//
//            int bitesLeft = maxBitesPerPatch;
//
//            for (Creature& c : creatures_) {
//                if (bitesLeft <= 0) break;
//                if (!c.isAlive()) continue;
//                if (c.species() != SpeciesRole::Prey) continue;
//                if (c.hunger() >= settings_.prey_hunger_threshold) continue;
//                if (!g.contains(c.position())) continue;
//
//                g.health -= 1.0f;
//                if (g.health < 0.0f) g.health = 0.0f;
//                c.add_hunger(2.0f, settings_.prey_hunger_max);
//
//                --bitesLeft;
//            }
//        }
    float eatCapacity = settings_.grass_eat_rate * dt; // units of health per second

    for (GrassPatch& g : grassPatches_) {
        if (g.health <= 0.0f) continue;

        float remaining = eatCapacity;

        for (Creature& c : creatures_) { // 12/5/2025 - does this even check to see if the creature is on the grass patch, or is a prey?
            if (remaining <= 0.0f) break;
            // same filters: alive, prey, hungry, contains(...)
            float bite = std::min(1.0f, remaining);
            g.health -= bite;
            remaining -= bite;
            c.add_hunger(2.0f, settings_.prey_hunger_max);
        }
    }

    
}

void Field::SetNumPrey(int num) {
    settings_.numprey = num;
}

void Field::SetNumPred(int num) {
    settings_.numpred = num;
}

void Field::SetFieldDimensions(float width, float height)
{
    settings_.x_max = settings_.x_min + width;
    settings_.y_max = settings_.y_min + height;
}

void Field::SetFieldWidth(float width)
{
    settings_.x_max = settings_.x_min + width;
}

void Field::SetFieldHeight(float height)
{
    settings_.y_max = settings_.y_min + height;
}

void Field::SetPreyMaxAge(float age)
{
    settings_.prey_max_age = age;
}

void Field::SetPredMaxAge(float age)
{
    settings_.pred_max_age = age;
}
