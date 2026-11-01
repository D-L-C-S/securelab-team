#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <semaphore.h>

#define SHM_NAME "/securelab_ipc_demo"

typedef struct {
    sem_t ready;
    char message[128];
} SharedData;

int main(void) {
    int fd = shm_open(SHM_NAME, O_CREAT | O_RDWR, 0600);

    if (fd == -1) {
        perror("shm_open");
        return 1;
    }

    if (ftruncate(fd, sizeof(SharedData)) == -1) {
        perror("ftruncate");
        return 1;
    }

    SharedData *shared = mmap(
        NULL, sizeof(SharedData),
        PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0
    );

    if (shared == MAP_FAILED) {
        perror("mmap");
        return 1;
    }

    close(fd);

    if (sem_init(&shared->ready, 1, 0) == -1) {
        perror("sem_init");
        return 1;
    }

    pid_t pid = fork();

    if (pid == -1) {
        perror("fork");
        return 1;
    }

    if (pid == 0) {
        sem_wait(&shared->ready);

        printf("Child received: %s\n", shared->message);

        munmap(shared, sizeof(SharedData));
        return 0;
    }

    strcpy(shared->message, "Hello through shared memory");

    printf("Parent wrote message to shared memory.\n");

    sem_post(&shared->ready);

    waitpid(pid, NULL, 0);

    sem_destroy(&shared->ready);
    munmap(shared, sizeof(SharedData));
    shm_unlink(SHM_NAME);

    return 0;
}

