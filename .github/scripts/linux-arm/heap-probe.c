#include <malloc/malloc.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { large_count = 2900, small_count = 8192 };

static const size_t large_size = 5259328;
static const size_t small_size = 65536;

static int fill(unsigned char **blocks, int count, size_t size) {
    for (int i = 0; i < count; i++) {
        blocks[i] = malloc(size);
        if (blocks[i] == NULL) {
            printf("allocation %d of %zu bytes failed\n", i, size);
            return 0;
        }
        blocks[i][0] = (unsigned char)i;
        blocks[i][size - 1] = (unsigned char)(i >> 8);
    }
    return 1;
}

static int check(unsigned char **blocks, int count, size_t size) {
    for (int i = 0; i < count; i++) {
        if (blocks[i][0] != (unsigned char)i || blocks[i][size - 1] != (unsigned char)(i >> 8) || malloc_size(blocks[i]) < size) {
            printf("block %d of %zu bytes is damaged\n", i, size);
            return 0;
        }
    }
    return 1;
}

int main(void) {
    static unsigned char *large[large_count];
    static unsigned char *small[small_count];
    if (!fill(large, large_count, large_size) || !fill(small, small_count, small_size)) {
        return 1;
    }
    if (!check(large, large_count, large_size) || !check(small, small_count, small_size)) {
        return 1;
    }
    printf("%zu MiB in use, last block at %p\n", (large_count * large_size + small_count * small_size) >> 20, (void *)large[large_count - 1]);
    for (int i = 0; i < large_count; i++) {
        free(large[i]);
    }
    for (int i = 0; i < small_count; i++) {
        free(small[i]);
    }
    return fill(large, large_count, large_size) && check(large, large_count, large_size) ? 0 : 1;
}
