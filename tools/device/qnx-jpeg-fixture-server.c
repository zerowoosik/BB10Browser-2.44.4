#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#define REQUEST_BYTES 2048
#define HEADER_BYTES 512
#define HTML_BYTES 4096
#define COPY_BYTES 16384

static int write_all(int fd, const void *buffer, size_t length)
{
    const unsigned char *cursor = buffer;

    while (length > 0) {
        ssize_t written = send(fd, cursor, length, 0);
        if (written < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        if (written == 0)
            return -1;
        cursor += (size_t)written;
        length -= (size_t)written;
    }
    return 0;
}

static int write_file_all(int fd, const void *buffer, size_t length)
{
    const unsigned char *cursor = buffer;

    while (length > 0) {
        ssize_t written = write(fd, cursor, length);
        if (written < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        if (written == 0)
            return -1;
        cursor += (size_t)written;
        length -= (size_t)written;
    }
    return 0;
}

static int send_header(int fd, int status, const char *content_type,
        long long content_length)
{
    char header[HEADER_BYTES];
    const char *status_text = status == 200 ? "200 OK" : "404 Not Found";
    int length = snprintf(header, sizeof(header),
            "HTTP/1.1 %s\r\n"
            "Content-Type: %s\r\n"
            "Content-Length: %lld\r\n"
            "Cache-Control: no-store\r\n"
            "Connection: close\r\n\r\n",
            status_text, content_type, content_length);

    if (length <= 0 || (size_t)length >= sizeof(header))
        return -1;
    return write_all(fd, header, (size_t)length);
}

static int send_file(int fd, const char *path)
{
    unsigned char buffer[COPY_BYTES];
    struct stat status;
    int file;

    if (stat(path, &status) != 0 || !S_ISREG(status.st_mode))
        return -1;
    file = open(path, O_RDONLY);
    if (file < 0)
        return -1;
    if (send_header(fd, 200, "image/jpeg", (long long)status.st_size) != 0) {
        close(file);
        return -1;
    }
    for (;;) {
        ssize_t count = read(file, buffer, sizeof(buffer));
        if (count < 0) {
            if (errno == EINTR)
                continue;
            close(file);
            return -1;
        }
        if (count == 0)
            break;
        if (write_all(fd, buffer, (size_t)count) != 0) {
            close(file);
            return -1;
        }
    }
    close(file);
    return 0;
}

static int send_html(int fd, int css_width)
{
    char html[HTML_BYTES];
    int length = snprintf(html, sizeof(html),
            "<!doctype html><html><head>"
            "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            "<title>jpeg-pending</title>"
            "<link rel=\"icon\" href=\"data:,\">"
            "<style>html,body{margin:0;background:#eee}"
            "img{display:block;width:%dpx;height:auto;margin:16px}</style>"
            "</head><body><p id=\"status\">jpeg-pending</p>"
            "<img id=\"fixture\" src=\"/image.jpg\" alt=\"jpeg-fixture\">"
            "<script>(function(){var i=document.getElementById('fixture'),"
            "s=document.getElementById('status');function done(v){s.textContent=v;"
            "document.title=v}i.onload=function(){done('jpeg-loaded-'+i.naturalWidth+'x'+i.naturalHeight)};"
            "i.onerror=function(){done('jpeg-error')};if(i.complete)"
            "done(i.naturalWidth?'jpeg-loaded-'+i.naturalWidth+'x'+i.naturalHeight:'jpeg-error')})()</script>"
            "</body></html>", css_width);

    if (length <= 0 || (size_t)length >= sizeof(html))
        return -1;
    if (send_header(fd, 200, "text/html; charset=utf-8", length) != 0)
        return -1;
    return write_all(fd, html, (size_t)length);
}

static int parse_integer(const char *text, long minimum, long maximum,
        const char *name)
{
    char *end = NULL;
    long value;

    errno = 0;
    value = strtol(text, &end, 10);
    if (errno != 0 || end == text || *end != '\0' ||
            value < minimum || value > maximum) {
        fprintf(stderr, "invalid %s: %s\n", name, text);
        return -1;
    }
    return (int)value;
}

int main(int argc, char **argv)
{
    const char *jpeg_path;
    struct sockaddr_in address;
    struct stat jpeg_status;
    int port;
    int maximum_requests;
    int idle_seconds;
    int css_width;
    int listener;
    int reuse = 1;
    int handled = 0;

    if (argc != 7) {
        fprintf(stderr,
                "usage: %s JPEG_PATH PORT MAX_REQUESTS IDLE_SECONDS CSS_WIDTH READY_FILE\n",
                argv[0]);
        return 2;
    }
    jpeg_path = argv[1];
    port = parse_integer(argv[2], 1024, 65535, "port");
    maximum_requests = parse_integer(argv[3], 2, 128, "maximum_requests");
    idle_seconds = parse_integer(argv[4], 10, 1800, "idle_seconds");
    css_width = parse_integer(argv[5], 1, 2048, "css_width");
    if (port < 0 || maximum_requests < 0 || idle_seconds < 0 || css_width < 0)
        return 2;
    if (stat(jpeg_path, &jpeg_status) != 0 ||
            !S_ISREG(jpeg_status.st_mode) || jpeg_status.st_size < 4) {
        fprintf(stderr, "invalid JPEG fixture path: %s errno=%d\n",
                jpeg_path, errno);
        return 2;
    }

    signal(SIGPIPE, SIG_IGN);
    listener = socket(AF_INET, SOCK_STREAM, 0);
    if (listener < 0) {
        perror("socket");
        return 3;
    }
    if (setsockopt(listener, SOL_SOCKET, SO_REUSEADDR,
                &reuse, sizeof(reuse)) != 0) {
        perror("setsockopt");
        close(listener);
        return 3;
    }
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = htons((unsigned short)port);
    if (bind(listener, (struct sockaddr *)&address, sizeof(address)) != 0) {
        perror("bind");
        close(listener);
        return 3;
    }
    if (listen(listener, 8) != 0) {
        perror("listen");
        close(listener);
        return 3;
    }

    {
        char ready_text[160];
        int ready_length;
        int ready = open(argv[6], O_WRONLY | O_CREAT | O_EXCL, 0644);
        if (ready < 0) {
            fprintf(stderr, "ready file creation failed: %s errno=%d\n",
                    argv[6], errno);
            close(listener);
            return 3;
        }
        ready_length = snprintf(ready_text, sizeof(ready_text),
                "pid=%ld port=%d jpeg_bytes=%lld\n",
                (long)getpid(), port, (long long)jpeg_status.st_size);
        if (ready_length <= 0 ||
                (size_t)ready_length >= sizeof(ready_text) ||
                write_file_all(ready, ready_text,
                    (size_t)ready_length) != 0) {
            fprintf(stderr, "ready file write failed: %s errno=%d\n",
                    argv[6], errno);
            close(ready);
            close(listener);
            return 3;
        }
        close(ready);
    }
    printf("QNX_JPEG_FIXTURE_READY pid=%ld port=%d max_requests=%d "
           "idle_seconds=%d css_width=%d jpeg_bytes=%lld\n",
            (long)getpid(), port, maximum_requests, idle_seconds, css_width,
            (long long)jpeg_status.st_size);
    fflush(stdout);

    while (handled < maximum_requests) {
        char request[REQUEST_BYTES];
        char method[16] = { 0 };
        char path[256] = { 0 };
        struct timeval timeout;
        fd_set readable;
        int selected;
        int client;
        ssize_t count;

        FD_ZERO(&readable);
        FD_SET(listener, &readable);
        timeout.tv_sec = idle_seconds;
        timeout.tv_usec = 0;
        selected = select(listener + 1, &readable, NULL, NULL, &timeout);
        if (selected < 0) {
            if (errno == EINTR)
                continue;
            perror("select");
            break;
        }
        if (selected == 0) {
            printf("QNX_JPEG_FIXTURE_IDLE_TIMEOUT handled=%d\n", handled);
            fflush(stdout);
            break;
        }
        client = accept(listener, NULL, NULL);
        if (client < 0) {
            if (errno == EINTR)
                continue;
            perror("accept");
            break;
        }
        count = recv(client, request, sizeof(request) - 1, 0);
        if (count > 0) {
            request[count] = '\0';
            if (sscanf(request, "%15s %255s", method, path) != 2) {
                snprintf(path, sizeof(path), "/invalid");
            }
        } else {
            snprintf(path, sizeof(path), "/empty");
        }
        handled++;
        printf("QNX_JPEG_FIXTURE_REQUEST index=%d method=%s path=%s\n",
                handled, method[0] ? method : "unknown", path);
        fflush(stdout);
        if (strcmp(method, "GET") == 0 && strcmp(path, "/image.jpg") == 0) {
            if (send_file(client, jpeg_path) != 0)
                fprintf(stderr, "send JPEG failed errno=%d\n", errno);
        } else if (strcmp(method, "GET") == 0 &&
                (strcmp(path, "/") == 0 || strcmp(path, "/index.html") == 0)) {
            if (send_html(client, css_width) != 0)
                fprintf(stderr, "send HTML failed errno=%d\n", errno);
        } else {
            static const char missing[] = "not found\n";
            if (send_header(client, 404, "text/plain; charset=utf-8",
                        sizeof(missing) - 1) == 0)
                write_all(client, missing, sizeof(missing) - 1);
        }
        close(client);
    }

    close(listener);
    printf("QNX_JPEG_FIXTURE_DONE handled=%d\n", handled);
    fflush(stdout);
    return 0;
}
