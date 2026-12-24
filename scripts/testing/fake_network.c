/* Finge otra red para el motor: mientras exista el archivo FAKE_NETWORK_FILE, getifaddrs() da
 * 10.9.9.9 en lugar de cada IPv4 que no sea la local. Al borrarlo, vuelven las de verdad, como al
 * cambiar de red. bind() acepta 10.9.9.9 (escucha en todas), como si el equipo la tuviera. Lo carga scripts/test-network-change.sh (DYLD_INSERT_LIBRARIES o LD_PRELOAD). */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <dlfcn.h>
#include <ifaddrs.h>
#include <netinet/in.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#define FAKE_ADDR "10.9.9.9"

static void disguise(struct ifaddrs *ifa)
{
	const char *file = getenv("FAKE_NETWORK_FILE");

	if (!file || access(file, F_OK) != 0)
		return;
	for (; ifa; ifa = ifa->ifa_next) {
		if (!ifa->ifa_addr || ifa->ifa_addr->sa_family != AF_INET)
			continue;
		struct sockaddr_in *in = (struct sockaddr_in *)ifa->ifa_addr;
		if ((ntohl(in->sin_addr.s_addr) >> 24) != 127)
			in->sin_addr.s_addr = inet_addr(FAKE_ADDR);
	}
}

/* La dirección que se pasa de verdad a bind(). */
static const struct sockaddr *bindable(const struct sockaddr *sa, struct sockaddr_in *any)
{
	if (!sa || sa->sa_family != AF_INET)
		return sa;
	memcpy(any, sa, sizeof(*any));
	if (any->sin_addr.s_addr != inet_addr(FAKE_ADDR))
		return sa;
	any->sin_addr.s_addr = htonl(INADDR_ANY);
	return (const struct sockaddr *)any;
}

#ifdef __APPLE__
static int fake_bind(int fd, const struct sockaddr *sa, socklen_t len)
{
	struct sockaddr_in any;
	return bind(fd, bindable(sa, &any), len);
}

static int fake_getifaddrs(struct ifaddrs **ifap)
{
	int err = getifaddrs(ifap);
	if (!err)
		disguise(*ifap);
	return err;
}

__attribute__((used, section("__DATA,__interpose"))) static struct {
	const void *replacement, *original;
} interpose[] = {{(const void *)fake_getifaddrs, (const void *)getifaddrs},
		 {(const void *)fake_bind, (const void *)bind}};
#else
int bind(int fd, const struct sockaddr *sa, socklen_t len)
{
	int (*real)(int, const struct sockaddr *, socklen_t) =
		(int (*)(int, const struct sockaddr *, socklen_t))dlsym(RTLD_NEXT, "bind");
	struct sockaddr_in any;
	return real(fd, bindable(sa, &any), len);
}

int getifaddrs(struct ifaddrs **ifap)
{
	int (*real)(struct ifaddrs **) = (int (*)(struct ifaddrs **))dlsym(RTLD_NEXT, "getifaddrs");
	int err = real(ifap);
	if (!err)
		disguise(*ifap);
	return err;
}
#endif
