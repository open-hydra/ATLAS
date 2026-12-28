# The plate file of the same deck with a plain connection on the interface (103), turned into the file the
# ablating connection must give: each 103 header becomes 307, and its line of integers, unchanged, gains
# Tinf and the B' table of [abl-if] in the writer's format. Every other line is copied as it is.
# usage: awk -f to-307.awk <plate-bc.txt of the 103 deck>
NF == 6 && $6 == "103" {
    sub(/103$/, "307"); print
    getline; print $0 "  3.0000000000000000E+02, bprime_tacot_earth.dat,"
    next
}
{ print }
