/* memory_overflow_demo.c
 * Mission 10: controlled buffer-overflow demonstration (observation only).
 * Do NOT add shellcode or payloads. This only shows what an unchecked copy does.
 */
#include <stdio.h>
#include <string.h>

int main(int argc, char *argv[]) {
    char buffer[16];
    /* Input comes from the command line so we can try a short one and a long one.
       Default is a safe, short string that fits inside the 16-byte buffer. */
    const char *input = (argc > 1) ? argv[1] : "short_input";

    printf("Copying %zu bytes into a 16-byte buffer...\n", strlen(input) + 1);

    /* INTENTIONALLY UNSAFE FOR THE LAB: there is no bounds check.
       memcpy writes past the end of buffer when input is longer than 16 bytes. */
    memcpy(buffer, input, strlen(input) + 1);

    printf("Program reached the end of the copy.\n");
    printf("buffer now holds: %s\n", buffer);
    return 0;
}
