/* Forward the compiled COBOL call to the local relational fixture. */
typedef int (*dli_handler)(char *, char *, char *, char *, char *);
static dli_handler handler;

void set_dli_handler(dli_handler callback) {
    handler = callback;
}

int CBLTDLI(char *call, char *pcb, char *record, char *ssa1, char *ssa2) {
    return handler(call, pcb, record, ssa1, ssa2);
}
