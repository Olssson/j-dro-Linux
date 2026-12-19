s/KEEP(\*(\.altinstr_replacement))/*(.altinstr_replacement)/
s/KEEP(\*(\.altinstr_aux))/*(.altinstr_aux)/
s#KEEP(\*(\.initcall4\.init))#KEEP(*(EXCLUDE_FILE(*lib/crypto/sha256.o) .initcall4.init))#
