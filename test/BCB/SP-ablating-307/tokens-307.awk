# Every 307 record of a solid bc.txt as FUSS reads it (IO_BC.f90, Count_Tokens): the line after the header
# holds exactly 11 blank- or comma-separated values, bs is js ks fs d11 d12 d21 d22, Tinf and the B' table;
# here Tinf = 300 and the table bprime_tacot_earth.dat of [abl-if]. n307 = the expected count of 307 records.
# usage: awk -v n307=24 -f tokens-307.awk <plate-bc.txt>
NF == 6 && $6 == "307" {
    n++
    getline; gsub(/,/, " ")
    if (NF != 11 || $10 + 0 != 300 || $11 != "bprime_tacot_earth.dat") bad++
}
END {
    printf "%d records 307 (expected %d), %d not of 11 values ending in 300 and bprime_tacot_earth.dat\n", n, n307, bad
    exit !(n == n307 && bad == 0)
}
