/*
 * Cross-process geometry record shared by the WPE WebProcess and the BB10 UI.
 * The file lives in /dev/shmem. Keep this layout in sync with the engine copy.
 */
#ifndef BB10_MEDIA_GEOMETRY_CONTRACT_H
#define BB10_MEDIA_GEOMETRY_CONTRACT_H

#include <stddef.h>
#include <stdint.h>

#define BB10_QNX_MEDIA_GEOMETRY_MAGIC 0x424d4731u /* BMG1 */
#define BB10_QNX_MEDIA_GEOMETRY_VERSION 1u
#define BB10_QNX_MEDIA_WINDOW_ID_MAX 80

#pragma pack(push, 1)
typedef struct BB10QNXMediaGeometryRecord {
    uint32_t magic;
    uint32_t version;
    uint32_t byteSize;
    uint32_t sequence;
    int32_t x;
    int32_t y;
    int32_t width;
    int32_t height;
    int32_t viewportWidth;
    int32_t viewportHeight;
    uint32_t visible;
    uint32_t reserved;
    uint64_t monotonicNanoseconds;
    char windowId[BB10_QNX_MEDIA_WINDOW_ID_MAX];
    uint32_t checksum;
} BB10QNXMediaGeometryRecord;
#pragma pack(pop)

typedef char BB10QNXMediaGeometryRecordSizeMustBe140[
    sizeof(BB10QNXMediaGeometryRecord) == 140 ? 1 : -1];
typedef char BB10QNXMediaGeometryChecksumOffsetMustBe136[
    offsetof(BB10QNXMediaGeometryRecord, checksum) == 136 ? 1 : -1];

static inline uint32_t bb10QNXMediaGeometryChecksum(
        const BB10QNXMediaGeometryRecord *record)
{
    const uint8_t *bytes = (const uint8_t *)record;
    uint32_t hash = 2166136261u;
    uint32_t index;

    for (index = 0; index < (uint32_t)offsetof(
            BB10QNXMediaGeometryRecord, checksum); ++index) {
        hash ^= bytes[index];
        hash *= 16777619u;
    }
    return hash;
}

#endif
