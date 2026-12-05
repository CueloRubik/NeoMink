#include "gamepads_linux.h"
#include <SDL3/SDL.h>

typedef struct {
    SDL_Gamepad *device;
    Uint32 held, pressed, released;
    float axes[NEOMINK_PAD_AXES];
} PadSlot;

struct NeoMinkGamepads {
    PadSlot slots[NEOMINK_PAD_SLOTS];
};

static bool has_device(const NeoMinkGamepads *pads, SDL_JoystickID id)
{
    for (int i = 0; i < NEOMINK_PAD_SLOTS; ++i) {
        SDL_Gamepad *device = pads->slots[i].device;
        if (device && SDL_GetGamepadID(device) == id) return true;
    }
    return false;
}

static void fill_empty_slots(NeoMinkGamepads *pads, const bool skip[NEOMINK_PAD_SLOTS])
{
    if (!SDL_HasGamepad()) return;
    int count = 0;
    SDL_JoystickID *ids = SDL_GetGamepads(&count);
    if (!ids) return;
    int slot = 0;
    for (int i = 0; i < count; ++i) {
        while (slot < NEOMINK_PAD_SLOTS && (skip[slot] || pads->slots[slot].device)) ++slot;
        if (slot == NEOMINK_PAD_SLOTS) break;
        if (!has_device(pads, ids[i])) pads->slots[slot].device = SDL_OpenGamepad(ids[i]);
    }
    SDL_free(ids);
}

NeoMinkGamepads *neomink_gamepads_open(void)
{
    if (!SDL_InitSubSystem(SDL_INIT_GAMEPAD)) return NULL;
    NeoMinkGamepads *pads = SDL_calloc(1, sizeof *pads);
    if (!pads) SDL_QuitSubSystem(SDL_INIT_GAMEPAD);
    return pads;
}

void neomink_gamepads_close(NeoMinkGamepads *pads)
{
    if (!pads) return;
    for (int i = 0; i < NEOMINK_PAD_SLOTS; ++i) {
        if (pads->slots[i].device) SDL_CloseGamepad(pads->slots[i].device);
    }
    SDL_free(pads);
    SDL_QuitSubSystem(SDL_INIT_GAMEPAD);
}

static float read_axis(SDL_Gamepad *device, int axis)
{
    const Sint16 value = SDL_GetGamepadAxis(device, (SDL_GamepadAxis)axis);
    if (axis == SDL_GAMEPAD_AXIS_LEFT_TRIGGER || axis == SDL_GAMEPAD_AXIS_RIGHT_TRIGGER)
        return value > 0 ? value / 32767.0f : 0.0f;
    return value < 0 ? value / 32768.0f : value / 32767.0f;
}

void neomink_gamepads_sample(NeoMinkGamepads *pads, bool focused)
{
    if (!pads) return;
    SDL_UpdateGamepads();
    bool removed[NEOMINK_PAD_SLOTS] = {false};
    bool vacant = false;
    for (int i = 0; i < NEOMINK_PAD_SLOTS; ++i) {
        PadSlot *slot = &pads->slots[i];
        if (slot->device && !SDL_GamepadConnected(slot->device)) {
            SDL_CloseGamepad(slot->device);
            slot->device = NULL;
            removed[i] = true;
        }
        if (!slot->device && !removed[i]) vacant = true;
    }
    if (vacant) fill_empty_slots(pads, removed);

    for (int i = 0; i < NEOMINK_PAD_SLOTS; ++i) {
        PadSlot *slot = &pads->slots[i];
        const bool readable = focused && slot->device;
        Uint32 held = 0;
        if (readable) {
            for (int button = 0; button < NEOMINK_PAD_BUTTONS; ++button) {
                if (SDL_GetGamepadButton(slot->device, (SDL_GamepadButton)button))
                    held |= 1u << button;
            }
        }
        slot->pressed = held & ~slot->held;
        slot->released = slot->held & ~held;
        slot->held = held;
        for (int axis = 0; axis < NEOMINK_PAD_AXES; ++axis)
            slot->axes[axis] = readable ? read_axis(slot->device, axis) : 0.0f;
    }
}

bool neomink_pad_connected(const NeoMinkGamepads *pads, int slot)
{
    return pads && slot >= 0 && slot < NEOMINK_PAD_SLOTS && pads->slots[slot].device;
}

bool neomink_pad_button(const NeoMinkGamepads *pads, int slot, int button, int mode)
{
    if (!pads || slot < 0 || slot >= NEOMINK_PAD_SLOTS ||
        button < 0 || button >= NEOMINK_PAD_BUTTONS) return false;
    const PadSlot *pad = &pads->slots[slot];
    const Uint32 mask = mode == NEOMINK_PAD_PRESSED ? pad->pressed :
                        mode == NEOMINK_PAD_RELEASED ? pad->released : pad->held;
    return (mask & (1u << button)) != 0;
}

float neomink_pad_axis(const NeoMinkGamepads *pads, int slot, int axis)
{
    if (!pads || slot < 0 || slot >= NEOMINK_PAD_SLOTS ||
        axis < 0 || axis >= NEOMINK_PAD_AXES) return 0.0f;
    return pads->slots[slot].axes[axis];
}
