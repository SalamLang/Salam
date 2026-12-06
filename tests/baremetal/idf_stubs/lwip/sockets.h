#pragma once
#include <stddef.h>
#include <stdint.h>

#define AF_INET 2
#define SOCK_STREAM 1

struct sockaddr {
    uint8_t sa_len;
    uint8_t sa_family;
    char sa_data[14];
};

typedef uint32_t socklen_t;

struct timeval {
    long tv_sec;
    long tv_usec;
};

typedef struct {
    uint32_t fds_bits[2];
} fd_set;

#define FD_ZERO(set) memset((set), 0, sizeof(fd_set))
#define FD_SET(fd, set) ((set)->fds_bits[(fd) / 32] |= (1u << ((fd) % 32)))

int socket(int domain, int type, int protocol);
int connect(int s, const struct sockaddr *name, socklen_t namelen);
int send(int s, const void *dataptr, size_t size, int flags);
int recv(int s, void *mem, size_t len, int flags);
int select(int maxfdp1, fd_set *readset, fd_set *writeset, fd_set *exceptset,
           struct timeval *timeout);
int close(int s);
