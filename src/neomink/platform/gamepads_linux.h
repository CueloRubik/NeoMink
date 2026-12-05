#ifndef NEOMINK_GAMEPADS_LINUX_H
#define NEOMINK_GAMEPADS_LINUX_H

#include <stdbool.h>

typedef struct NeoMinkGamepads NeoMinkGamepads;

enum { NEOMINK_PAD_SLOTS = 4, NEOMINK_PAD_BUTTONS = 15, NEOMINK_PAD_AXES = 6 };
enum { NEOMINK_PAD_HELD, NEOMINK_PAD_PRESSED, NEOMINK_PAD_RELEASED };

NeoMinkGamepads *neomink_gamepads_open(void);
void neomink_gamepads_close(NeoMinkGamepads *pads);
void neomink_gamepads_sample(NeoMinkGamepads *pads, bool focused);
bool neomink_pad_connected(const NeoMinkGamepads *pads, int slot);
bool neomink_pad_button(const NeoMinkGamepads *pads, int slot, int button, int mode);
float neomink_pad_axis(const NeoMinkGamepads *pads, int slot, int axis);

#endif
