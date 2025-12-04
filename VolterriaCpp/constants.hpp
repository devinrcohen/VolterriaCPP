//
//  constants.hpp
//  Volterria
//
//  Created by Devin R Cohen on 12/1/25.
//

#pragma once

// Core simulation constants and simple enums.
// All of the UI / rendering specific constants (sprite sizes, SFML types, etc.)
// have been removed so this header can be reused on any platform.

#include <cstddef>

enum class Direction : int { Side = 0, Down = 1, Up = 2 };
enum class Face : int { Left = -1, Right = 1 };

// Species role used throughout the simulation core.
// Kept as a scoped enum so it is easy to bridge into Swift / Obj-C.
enum class SpeciesRole : int { Prey = 0, Predator = 1 };

// Default creature counts for a fresh field.
constexpr std::size_t numprey_default  = 200;
constexpr std::size_t numpred_default  = 20;

// Maximum recommended speed (units / second). This is used by the
// acceleration logic to keep velocities from exploding.
constexpr float vmax_default = 100.0f;

// Default period between hunger ticks (seconds).
constexpr float hunger_tick_seconds_default = 0.5f;


