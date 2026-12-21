set -eu
gcc -I"$efi/include/efi" -I"$efi/include/efi/x86_64" -DGNU_EFI_USE_MS_ABI \
    -O2 -Wall -Wextra -ffreestanding -fno-stack-protector -fpic -fshort-wchar \
    -mno-red-zone -fno-strict-aliasing -fno-builtin -c "$src" -o main.o
ld -nostdlib -znocombreloc -T "$efi/lib/elf_x86_64_efi.lds" -shared -Bsymbolic \
    "$efi/lib/crt0-efi-x86_64.o" main.o -L"$efi/lib" -lefi -lgnuefi -o menu.so
objcopy -j .text -j .sdata -j .data -j .dynamic -j .dynsym -j .rel -j .rela \
    -j .rodata -j .reloc -O pei-x86-64 --subsystem=efi-app menu.so "$out"
