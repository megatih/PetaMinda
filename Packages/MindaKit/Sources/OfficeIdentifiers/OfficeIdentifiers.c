#include "OfficeIdentifiers.h"
#include <CommonCrypto/CommonDigest.h>

void OfficePNGIdentifier(const void *bytes, uint32_t length, uint8_t output[16]) {
    // MS-ODRAW 2.2.28 fixes the algorithm for this compatibility field.
    // This value is used only as a media identifier.
    _Static_assert(CC_MD4_DIGEST_LENGTH == 16, "OfficeArt image identifier length");
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CC_MD4(bytes, length, output);
#pragma clang diagnostic pop
}
