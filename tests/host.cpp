#include "runner.h"
#include <fstream>
#include <iostream>
#include <sstream>

static std::string read(const char* path)
{
    std::ifstream f(path);
    std::stringstream s;
    s << f.rdbuf();
    return s.str();
}

// usage: host <mock> <script> [check]
int main(int argc, char** argv)
{
    if (argc > 3)
        std::cout << checkScript(read(argv[2]));
    else
        std::cout << runScript(read(argv[1]), read(argv[2]), 3.0);
}
