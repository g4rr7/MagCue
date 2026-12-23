CC = clang
CFLAGS = -std=c11 -Wall -Wextra -Werror -O2

.PHONY: all

all: build/beacon-led build/beacon-backlight

build/beacon-led: native/led.c
	mkdir -p build
	$(CC) $(CFLAGS) $< -framework IOKit -framework CoreFoundation -framework ApplicationServices -o $@

build/beacon-backlight: native/backlight.m
	mkdir -p build
	$(CC) -fobjc-arc -Wall -Wextra -Werror -O2 $< -framework Foundation -o $@
