/* memory_overflow_demo.c
 * Mission 11: reused to compare protected vs unprotected builds (observation only).
 * Do NOT add shellcode or payloads.
 */
#include <stdio.h>
#include <string.h>

int main(int argc, char *argv[]) {
    char buffer[16];
    const char *input = (argc > 1) ? argv[1] : "short_input";
    printf("Copying %zu bytes into a 16-byte buffer...\n", strlen(input) + 1);
    memcpy(buffer, input, strlen(input) + 1);   /* intentionally unbounded */
    printf("Program reached the end of the copy.\n");
    printf("buffer now holds: %s\n", buffer);
    return 0;
}
