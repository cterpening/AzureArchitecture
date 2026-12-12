#!/bin/sh
# Run on the AIX host against the quiesced Db2 and NAS copies.
set -eu
umask 077
if [ "$#" -ne 2 ] || [ "$(uname -s)" != AIX ]; then
    echo "Run on AIX with an archive mount and a fresh evidence directory." >&2
    exit 2
fi
archive=$1
evidence=$2
: "${JAVA_HOME:?Set the approved IBM JVM home}"
: "${CASE_CLASSES:?Set the directory containing the Java 8 CaseReader.class}"
: "${DB2_JDBC_JAR:?Set the approved JCC driver path}"
: "${CASE_JDBC_URL:?Set the Db2 URL for the frozen database}"
mkdir "$evidence"
{
    uname -s
    oslevel -s
    getconf KERNEL_BITMODE
    "$JAVA_HOME/bin/java" -version
    cksum "$CASE_CLASSES/CaseReader.class" "$DB2_JDBC_JAR"
    df -P "$archive"
} > "$evidence/runtime.txt" 2>&1
"$JAVA_HOME/bin/java" -cp "$CASE_CLASSES:$DB2_JDBC_JAR" CaseReader "$archive" "$evidence/source.tsv"
