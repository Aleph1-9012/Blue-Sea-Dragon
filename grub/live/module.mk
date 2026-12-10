bsd_live.module: $(BSD_SOURCE) $(dir $(BSD_SOURCE))sine.h
	$(CC) $(DEFS) $(DEFAULT_INCLUDES) $(AM_CPPFLAGS) $(CPPFLAGS_MODULE) $(CPPFLAGS) $(AM_CFLAGS) $(CFLAGS_MODULE) $(CFLAGS) -ffile-prefix-map=$(dir $(BSD_SOURCE))= -c $< -o $@

bsd_live.mod: bsd_live.module genmod.sh build-grub-module-verifier
	printf 'bsd_live: gfxmenu\n' > bsd-moddep.lst
	sh genmod.sh bsd-moddep.lst bsd_live.module build-grub-module-verifier $@
