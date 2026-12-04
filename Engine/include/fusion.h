#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct EGFusion EGFusion;
typedef struct { uint32_t size_bytes; int32_t move, completed_depth, elapsed_ms; uint64_t nodes; int32_t reason, reserved; } EGFusionResultV1;
/* Private experimental bridge. 15x15 freestyle; exact ordered black-first moves.
 * Caller supplies the independently trusted SHA256. No output modified on error.
 * ms=0 means finite trainer-chosen geometry with no wall deadline.
 * reason: 0 completed, 1 immediate/VCF win, 2 block, 3 only move.
 * Separate instances can run concurrently. One call per instance at a time. */
EGFusion *eg_fusion_load_v1(const char *path,const char *expected_sha256);
void eg_fusion_destroy_v1(EGFusion *);
int eg_fusion_sha256_v1(const EGFusion *,char *out65,int capacity);
int eg_fusion_best_v1(EGFusion *,const int32_t *moves,int count,int64_t ms,EGFusionResultV1 *out);
void eg_fusion_cancel_v1(EGFusion *);
#ifdef __cplusplus
}
#endif
