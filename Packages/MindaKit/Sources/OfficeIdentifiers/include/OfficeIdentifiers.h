#pragma once
#include <stdint.h>

/// Required 16-byte image identifier in an OfficeArtBlipPNG record.
void OfficePNGIdentifier(const void *bytes, uint32_t length, uint8_t output[16]);
