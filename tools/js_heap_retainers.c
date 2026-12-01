// SPDX-License-Identifier: BSD-2-Clause
// Reads an object dump of the collected JavaScript heap (VOX_JS_HEAP_OBJECTS)
// and reports which references keep its memory alive: the dominator tree of the
// objects reachable from the roots. An object's retained size is what would be
// freed without it. Pointers are found conservatively, as the collector does.
//
//   cc -O2 -o js_heap_retainers tools/js_heap_retainers.c
//   js_heap_retainers DUMP [MINIMUM_MB]        the tree of large retainers
//   js_heap_retainers DUMP -p ADDRESS          an object: words, referrers, dominators
//   js_heap_retainers DUMP -s TEXT             objects that refer to a string TEXT
//   js_heap_retainers DUMP -x ADDRESS+BYTES... what dies without the references
//                                              in these ranges, by object size
//   js_heap_retainers DUMP -t FILE             what dies without the references to
//                                              the objects listed in FILE, and
//                                              what holds them
//   js_heap_retainers DUMP -l FILE LABEL...    how many objects of FILE stay
//                                              reachable without the roots with
//                                              these labels
//   js_heap_retainers DUMP -r ADDRESS RANGE... a shortest path from a root to an
//                                              object, without these ranges
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    uint64_t address, size, kind;
    const char *name;
    const uint64_t *words;
} Object;

static Object *objects;
static uint32_t count;
static uint32_t *first_edge, *edges, *order, *position, *dominator;
static uint64_t *retained;
static uint32_t reached;

static int by_address(const void *a, const void *b) {
    uint64_t x = ((const Object *)a)->address, y = ((const Object *)b)->address;
    return x < y ? -1 : x > y;
}

static uint32_t find(uint64_t word) {
    uint32_t low = 0, high = count;
    while (low < high) {
        uint32_t middle = low + (high - low) / 2;
        if (objects[middle].address <= word) low = middle + 1; else high = middle;
    }
    if (!low) return UINT32_MAX;
    Object *o = &objects[low - 1];
    return o->kind != 3 && word - o->address < o->size ? low - 1 : UINT32_MAX;
}

static int text_at(uint64_t address, uint64_t length, char *out, size_t limit) {
    if (!length || length > 400) return 0;
    uint32_t low = 0, high = count;
    while (low < high) {
        uint32_t middle = low + (high - low) / 2;
        if (objects[middle].address <= address) low = middle + 1; else high = middle;
    }
    if (!low) return 0;
    Object *o = &objects[low - 1];
    uint64_t offset = address - o->address;
    if (offset > o->size || length > o->size - offset) return 0;
    const unsigned char *bytes = (const unsigned char *)o->words + offset;
    uint64_t shown = length < limit - 1 ? length : limit - 1;
    for (uint64_t i = 0; i < length; i++) if (bytes[i] < 32 || bytes[i] > 126) return 0;
    memcpy(out, bytes, shown);
    out[shown] = 0;
    return 1;
}

static void describe(uint32_t index) {
    Object *o = &objects[index];
    if (o->kind == 3) { printf("root '%s' %llx+%llu", o->name, o->address, o->size); return; }
    printf("%llx size %llu", o->address, o->size);
    int shown = 0;
    for (uint64_t i = 0; i + 1 < o->size / 8 && shown < 4 && o->kind == 1; i++) {
        char text[48];
        if (o->words[i] > 4096 && text_at(o->words[i], o->words[i + 1], text, sizeof text)) {
            printf(" +%llu\"%s\"", i * 8, text);
            shown++;
        }
    }
}

static int by_retained(const void *a, const void *b) {
    uint64_t x = retained[*(const uint32_t *)a], y = retained[*(const uint32_t *)b];
    return x > y ? -1 : x < y;
}

typedef struct { uint64_t size, objects; } SizeClass;
static int by_bytes(const void *a, const void *b) {
    uint64_t x = ((const SizeClass *)a)->size * ((const SizeClass *)a)->objects;
    uint64_t y = ((const SizeClass *)b)->size * ((const SizeClass *)b)->objects;
    return x > y ? -1 : x < y;
}

// Reachability without the words in the excluded ranges.
static void what_if(uint32_t wanted, int ranges, char **range) {
    char *seen = calloc(count + 1, 1);
    uint32_t *queue = malloc((count + 1) * sizeof *queue), *came = malloc((count + 1) * sizeof *came), head = 0, tail = 0;
    uint64_t start[64], end[64];
    if (ranges > 64) ranges = 64;
    for (int i = 0; i < ranges; i++) {
        char *rest;
        start[i] = strtoull(range[i], &rest, 16);
        end[i] = start[i] + (*rest == '+' ? strtoull(rest + 1, NULL, 10) : 8);
    }
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind == 3) { seen[i] = 1; came[i] = UINT32_MAX; queue[tail++] = i; }
    while (head < tail) {
        uint32_t node = queue[head++];
        if (objects[node].kind == 2) continue;
        for (uint64_t w = 0; w < objects[node].size / 8; w++) {
            uint64_t word = objects[node].words[w], at = objects[node].address + w * 8;
            if (word < 65536) continue;
            int excluded = 0;
            for (int i = 0; i < ranges; i++) if (at >= start[i] && at < end[i]) excluded = 1;
            if (excluded) continue;
            uint32_t target = find(word);
            if (target != UINT32_MAX && !seen[target]) { seen[target] = 1; came[target] = node; queue[tail++] = target; }
        }
    }
    if (wanted != UINT32_MAX) {
        if (!seen[wanted]) { printf("unreachable\n"); return; }
        for (uint32_t node = wanted; node != UINT32_MAX; node = came[node]) {
            describe(node);
            if (came[node] != UINT32_MAX) for (uint64_t w = 0; w < objects[came[node]].size / 8; w++) {
                uint64_t word = objects[came[node]].words[w], at = objects[came[node]].address + w * 8;
                int excluded = 0;
                for (int i = 0; i < ranges; i++) if (at >= start[i] && at < end[i]) excluded = 1;
                if (!excluded && word >= objects[node].address && word - objects[node].address < objects[node].size) {
                    printf("  <- at +%llu (%llx) of", w * 8, objects[came[node]].address + w * 8);
                    break;
                }
            }
            printf("\n");
        }
        return;
    }
    uint64_t dead = 0, dead_objects = 0;
    SizeClass *classes = calloc(count + 1, sizeof *classes);
    uint32_t n = 0;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind != 3 && !seen[i] && position[i] != UINT32_MAX) {
        dead += objects[i].size;
        dead_objects++;
        uint32_t c = 0;
        while (c < n && classes[c].size != objects[i].size) c++;
        if (c == n) classes[n++].size = objects[i].size;
        classes[c].objects++;
    }
    printf("would free %.2f MB in %llu objects\n", dead / 1e6, dead_objects);
    qsort(classes, n, sizeof *classes, by_bytes);
    for (uint32_t c = 0; c < n && c < 16; c++) printf("  size %llu: %llu objects, %.2f MB\n", classes[c].size, classes[c].objects, classes[c].size * classes[c].objects / 1e6);
}

static void without_labels(const char *path, int labels, char **label) {
    FILE *in = fopen(path, "r");
    if (!in) { perror(path); return; }
    char *target = calloc(count + 1, 1), *seen = calloc(count + 1, 1), line[64];
    while (fgets(line, sizeof line, in)) {
        uint32_t index = find(strtoull(line, NULL, 16));
        if (index != UINT32_MAX) target[index] = 1;
    }
    fclose(in);
    uint32_t *queue = malloc((count + 1) * sizeof *queue), head = 0, tail = 0;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind == 3) {
        int skipped = 0;
        for (int l = 0; l < labels; l++) if (!strcmp(objects[i].name, label[l])) skipped = 1;
        if (!skipped) { seen[i] = 1; queue[tail++] = i; }
    }
    while (head < tail) {
        uint32_t node = queue[head++];
        for (uint32_t e = first_edge[node]; e < first_edge[node + 1]; e++) if (!seen[edges[e]]) { seen[edges[e]] = 1; queue[tail++] = edges[e]; }
    }
    uint64_t left = 0, all = 0, dead = 0;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind != 3) {
        if (target[i]) { all++; left += seen[i]; }
        if (!seen[i] && position[i] != UINT32_MAX) dead += objects[i].size;
    }
    printf("%llu of %llu stay reachable; %.2f MB would go\n", left, all, dead / 1e6);
}

typedef struct { char name[64]; uint64_t references; uint32_t example; } Holder;
static int by_references(const void *a, const void *b) {
    uint64_t x = ((const Holder *)a)->references, y = ((const Holder *)b)->references;
    return x > y ? -1 : x < y;
}

static void without_targets(const char *path) {
    FILE *in = fopen(path, "r");
    if (!in) { perror(path); return; }
    char *target = calloc(count + 1, 1), *seen = calloc(count + 1, 1), line[64];
    while (fgets(line, sizeof line, in)) {
        uint32_t index = find(strtoull(line, NULL, 16));
        if (index != UINT32_MAX) target[index] = 1;
    }
    fclose(in);
    uint32_t *queue = malloc((count + 1) * sizeof *queue), head = 0, tail = 0, n = 0;
    Holder *holders = calloc(1 << 16, sizeof *holders);
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind == 3) { seen[i] = 1; queue[tail++] = i; }
    while (head < tail) {
        uint32_t node = queue[head++];
        if (objects[node].kind == 2) continue;
        for (uint64_t w = 0; w < objects[node].size / 8; w++) {
            uint64_t word = objects[node].words[w];
            if (word < 65536) continue;
            uint32_t next = find(word);
            if (next == UINT32_MAX) continue;
            if (target[next]) {
                char name[64];
                if (objects[node].kind == 3) snprintf(name, sizeof name, "root %s %llx", objects[node].name, objects[node].address);
                else if (objects[node].size <= 1024) snprintf(name, sizeof name, "size %llu +%llu", objects[node].size, w * 8);
                else snprintf(name, sizeof name, "size %llu", objects[node].size);
                uint32_t h = 0;
                while (h < n && strcmp(holders[h].name, name)) h++;
                if (h == n && n < 1 << 16) { strcpy(holders[n].name, name); holders[n++].example = node; }
                if (h < n) holders[h].references++;
                continue;
            }
            if (!seen[next]) { seen[next] = 1; queue[tail++] = next; }
        }
    }
    uint64_t dead = 0;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind != 3 && !seen[i] && position[i] != UINT32_MAX) dead += objects[i].size;
    printf("would free %.2f MB; holders:\n", dead / 1e6);
    qsort(holders, n, sizeof *holders, by_references);
    for (uint32_t h = 0; h < n && h < 40; h++) printf("  %llu %s, such as %llx\n", holders[h].references, holders[h].name, objects[holders[h].example].address);
}

static uint32_t *child_first, *child_next;
static void tree(uint32_t index, int depth, uint64_t minimum) {
    uint32_t children = 0;
    for (uint32_t c = child_first[index]; c != UINT32_MAX; c = child_next[c]) if (retained[c] >= minimum) children++;
    uint32_t *sorted = malloc((children + 1) * sizeof *sorted);
    uint32_t n = 0;
    for (uint32_t c = child_first[index]; c != UINT32_MAX; c = child_next[c]) if (retained[c] >= minimum) sorted[n++] = c;
    qsort(sorted, n, sizeof *sorted, by_retained);
    for (uint32_t i = 0; i < n && i < 40; i++) {
        printf("%*s%.2f MB ", depth * 2, "", retained[sorted[i]] / 1e6);
        describe(sorted[i]);
        printf("\n");
        if (depth < 24) tree(sorted[i], depth + 1, minimum);
    }
    free(sorted);
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    FILE *in = fopen(argv[1], "r");
    if (!in) { perror(argv[1]); return 1; }
    fseek(in, 0, SEEK_END);
    long size = ftell(in);
    rewind(in);
    char *data = malloc(size);
    if (fread(data, 1, size, in) != (size_t)size) return 1;
    uint32_t capacity = 1 << 20;
    objects = malloc(capacity * sizeof *objects);
    for (long offset = 0; offset + 24 <= size;) {
        uint64_t head[3];
        memcpy(head, data + offset, 24);
        offset += 24;
        Object o = {head[1], head[2], head[0], NULL, NULL};
        if (o.kind == 3) { o.name = data + offset; offset += 56; }
        char *copy = data + offset;
        if ((uintptr_t)copy & 7) { copy = malloc(o.size + 8); memcpy(copy, data + offset, o.size); }
        o.words = (const uint64_t *)copy;
        offset += (long)o.size;
        if (count + 1 >= capacity) objects = realloc(objects, (capacity *= 2) * sizeof *objects);
        objects[count++] = o;
    }
    qsort(objects, count, sizeof *objects, by_address);
    uint32_t root = count; // a virtual node above every root range
    first_edge = calloc(count + 3, sizeof *first_edge);
    uint64_t total_edges = 0, edge_capacity = 1 << 22;
    edges = malloc(edge_capacity * sizeof *edges);
    for (uint32_t i = 0; i < count; i++) {
        first_edge[i] = (uint32_t)total_edges;
        if (objects[i].kind == 2) continue;
        uint32_t last = UINT32_MAX;
        for (uint64_t w = 0; w < objects[i].size / 8; w++) {
            uint64_t word = objects[i].words[w];
            if (word < 65536) continue;
            uint32_t target = find(word);
            if (target == UINT32_MAX || target == i || target == last) continue;
            last = target;
            if (total_edges == edge_capacity) edges = realloc(edges, (edge_capacity *= 2) * sizeof *edges);
            edges[total_edges++] = target;
        }
    }
    first_edge[count] = (uint32_t)total_edges;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind == 3) {
        if (total_edges == edge_capacity) edges = realloc(edges, (edge_capacity *= 2) * sizeof *edges);
        edges[total_edges++] = i;
    }
    first_edge[count + 1] = (uint32_t)total_edges;
    // Postorder, then Cooper-Harvey-Kennedy.
    order = malloc((count + 1) * sizeof *order);
    position = malloc((count + 1) * sizeof *position);
    for (uint32_t i = 0; i <= count; i++) position[i] = UINT32_MAX;
    uint32_t *stack = malloc((count + 1) * sizeof *stack), *cursor = malloc((count + 1) * sizeof *cursor), top = 0;
    char *seen = calloc(count + 1, 1);
    stack[top] = root; cursor[top++] = first_edge[root]; seen[root] = 1;
    while (top) {
        uint32_t node = stack[top - 1];
        if (cursor[top - 1] < first_edge[node + 1]) {
            uint32_t next = edges[cursor[top - 1]++];
            if (!seen[next]) { seen[next] = 1; stack[top] = next; cursor[top++] = first_edge[next]; }
        } else { position[node] = reached; order[reached++] = node; top--; }
    }
    uint32_t *back_first = calloc(count + 2, sizeof *back_first), *back = malloc((total_edges + 1) * sizeof *back);
    for (uint64_t e = 0; e < total_edges; e++) back_first[edges[e] + 1]++;
    for (uint32_t i = 0; i <= count; i++) back_first[i + 1] += back_first[i];
    uint32_t *fill = malloc((count + 2) * sizeof *fill);
    memcpy(fill, back_first, (count + 2) * sizeof *fill);
    for (uint32_t i = 0; i <= count; i++) for (uint32_t e = first_edge[i]; e < first_edge[i + 1]; e++) back[fill[edges[e]]++] = i;
    dominator = malloc((count + 1) * sizeof *dominator);
    for (uint32_t i = 0; i <= count; i++) dominator[i] = UINT32_MAX;
    dominator[root] = root;
    for (int changed = 1; changed;) {
        changed = 0;
        for (uint32_t k = reached; k-- > 0;) {
            uint32_t node = order[k];
            if (node == root) continue;
            uint32_t best = UINT32_MAX;
            for (uint32_t e = back_first[node]; e < back_first[node + 1]; e++) {
                uint32_t p = back[e];
                if (position[p] == UINT32_MAX || dominator[p] == UINT32_MAX) continue;
                if (best == UINT32_MAX) { best = p; continue; }
                uint32_t a = p, b = best;
                while (a != b) {
                    while (position[a] < position[b]) a = dominator[a];
                    while (position[b] < position[a]) b = dominator[b];
                }
                best = a;
            }
            if (dominator[node] != best) { dominator[node] = best; changed = 1; }
        }
    }
    retained = calloc(count + 1, sizeof *retained);
    uint64_t live = 0, unreached = 0;
    for (uint32_t i = 0; i < count; i++) if (objects[i].kind != 3) {
        if (position[i] == UINT32_MAX) unreached += objects[i].size; else live += objects[i].size;
    }
    for (uint32_t k = 0; k < reached; k++) {
        uint32_t node = order[k];
        if (node == root) continue;
        if (objects[node].kind != 3) retained[node] += objects[node].size;
        retained[dominator[node]] += retained[node];
    }
    printf("%u records, %llu edges, reachable %.1f MB, marked but not reached from these roots %.1f MB\n",
           count, total_edges, live / 1e6, unreached / 1e6);
    child_first = malloc((count + 1) * sizeof *child_first);
    child_next = malloc((count + 1) * sizeof *child_next);
    for (uint32_t i = 0; i <= count; i++) child_first[i] = UINT32_MAX;
    for (uint32_t i = 0; i < count; i++) if (position[i] != UINT32_MAX) {
        child_next[i] = child_first[dominator[i]];
        child_first[dominator[i]] = i;
    }
    if (argc > 3 && !strcmp(argv[2], "-p")) {
        uint64_t address = strtoull(argv[3], NULL, 16);
        uint32_t index = find(address);
        if (index == UINT32_MAX) { printf("no object\n"); return 1; }
        describe(index);
        printf(" retained %.2f MB\n", retained[index] / 1e6);
        for (uint64_t w = 0; w < objects[index].size / 8 && w < 128; w++) {
            uint64_t word = objects[index].words[w];
            if (!word) continue;
            uint32_t target = word < 65536 ? UINT32_MAX : find(word);
            printf("  +%-5llu %llx", w * 8, word);
            if (target != UINT32_MAX) { printf(" -> "); describe(target); printf(" retained %.2f", retained[target] / 1e6); }
            printf("\n");
        }
        uint32_t shown = 0;
        for (uint32_t e = back_first[index]; e < back_first[index + 1] && shown < 60; e++, shown++) {
            printf("  from ");
            describe(back[e]);
            for (uint64_t w = 0; w < objects[back[e]].size / 8; w++) {
                uint64_t word = objects[back[e]].words[w];
                if (word >= objects[index].address && word - objects[index].address < objects[index].size) { printf(" at +%llu", w * 8); break; }
            }
            printf(" retained %.2f%s\n", retained[back[e]] / 1e6, position[back[e]] == UINT32_MAX ? " (not reached)" : "");
        }
        for (uint32_t node = index, n = 0; node != root && n < 40; n++) {
            node = dominator[node];
            if (node == root) break;
            printf("  dominated by ");
            describe(node);
            printf(" retained %.2f MB\n", retained[node] / 1e6);
        }
        return 0;
    }
    if (argc > 3 && !strcmp(argv[2], "-x")) {
        what_if(UINT32_MAX, argc - 3, argv + 3);
        return 0;
    }
    if (argc > 3 && !strcmp(argv[2], "-l")) {
        without_labels(argv[3], argc - 4, argv + 4);
        return 0;
    }
    if (argc > 3 && !strcmp(argv[2], "-t")) {
        without_targets(argv[3]);
        return 0;
    }
    if (argc > 3 && !strcmp(argv[2], "-r")) {
        uint32_t wanted = find(strtoull(argv[3], NULL, 16));
        if (wanted == UINT32_MAX) { printf("no object\n"); return 1; }
        what_if(wanted, argc - 4, argv + 4);
        return 0;
    }
    if (argc > 3 && !strcmp(argv[2], "-s")) {
        int shown = 0;
        for (uint32_t i = 0; i < count && shown < 200; i++) {
            if (objects[i].kind == 2) continue;
            for (uint64_t w = 0; w + 1 < objects[i].size / 8; w++) {
                char text[400];
                if (objects[i].words[w] > 4096 && text_at(objects[i].words[w], objects[i].words[w + 1], text, sizeof text) && !strcmp(text, argv[3])) {
                    describe(i);
                    printf(" at +%llu retained %.3f MB\n", w * 8, retained[i] / 1e6);
                    shown++;
                    break;
                }
            }
        }
        return 0;
    }
    tree(root, 0, (uint64_t)((argc > 2 ? atof(argv[2]) : 1.0) * 1e6));
    return 0;
}
