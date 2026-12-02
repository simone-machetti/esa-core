// -----------------------------------------------------------------------------
// Author: Simone Machetti
// SPDX-License-Identifier: Apache-2.0
//
// Description:
//   C++ top of the simulation of tb_top_mini_mcu: the main loop of the
//   simulator and the bridge between the JTAG port of the testbench and a
//   debugger. With the plusarg JTAG_PORT=<port> the bridge listens on that TCP
//   port of the local host for OpenOCD and its remote_bitbang adapter, which
//   sends one character per action: '0' to '7' set the clock, mode and data
//   pins, 'R' asks for the data output, 'Q' closes the connection; the reset
//   and blink characters are ignored. One character is served per time step of
//   the simulation, so a pin change is evaluated before the next one arrives.
//   While no debugger is connected the bridge looks for one only every
//   IDLE_STEPS time steps, to keep the simulation fast. Without the plusarg the
//   port is held idle. The exit code is 0 when the simulation ends with
//   $finish.
// -----------------------------------------------------------------------------

#include <cstdio>
#include <cstdlib>
#include <fcntl.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
#include <verilated.h>
#include "Vtb_top_mini_mcu.h"

class JtagBridge {
public:
    explicit JtagBridge(int port)
    {
        sockaddr_in addr{};
        int         on = 1;

        addr.sin_family      = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        addr.sin_port        = htons(port);
        server               = socket(AF_INET, SOCK_STREAM, 0);
        setsockopt(server, SOL_SOCKET, SO_REUSEADDR, &on, sizeof(on));
        if (bind(server, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) || listen(server, 1)) {
            std::perror("JTAG: cannot listen");
            std::exit(1);
        }
        fcntl(server, F_SETFL, O_NONBLOCK);
        std::printf("JTAG: listening on port %d\n", port);
        std::fflush(stdout);
    }

    void step(Vtb_top_mini_mcu& top)
    {
        if (pos == len && !receive()) {
            return;
        }
        char c = buffer[pos++];
        if (c >= '0' && c <= '7') {
            top.jtag_tck_i = (c - '0') >> 2 & 1;
            top.jtag_tms_i = (c - '0') >> 1 & 1;
            top.jtag_tdi_i = (c - '0') & 1;
        } else if (c == 'R') {
            char tdo = top.jtag_tdo_o ? '1' : '0';
            if (write(client, &tdo, 1) != 1) {
                disconnect();
            }
        } else if (c == 'Q') {
            disconnect();
        }
    }

private:
    static constexpr int IDLE_STEPS = 64;

    bool receive()
    {
        if (wait > 0) {
            wait--;
            return false;
        }
        if (client < 0) {
            client = accept(server, nullptr, nullptr);
            if (client >= 0) {
                fcntl(client, F_SETFL, O_NONBLOCK);
                std::printf("JTAG: debugger connected\n");
                std::fflush(stdout);
            }
        }
        ssize_t n = client < 0 ? -1 : read(client, buffer, sizeof(buffer));
        if (n == 0) {
            disconnect();
        }
        if (n <= 0) {
            wait = client < 0 ? IDLE_STEPS : 0;
            return false;
        }
        pos = 0;
        len = n;
        return true;
    }

    void disconnect()
    {
        close(client);
        client = -1;
        pos    = len;
        std::printf("JTAG: debugger disconnected\n");
        std::fflush(stdout);
    }

    int     server = -1;
    int     client = -1;
    int     wait   = 0;
    ssize_t pos    = 0;
    ssize_t len    = 0;
    char    buffer[4096];
};

int main(int argc, char** argv)
{
    VerilatedContext context;
    context.threads(1);
    context.commandArgs(argc, argv);
    context.traceEverOn(true);

    Vtb_top_mini_mcu top{&context, ""};
    top.jtag_tck_i = 0;
    top.jtag_tms_i = 1;
    top.jtag_tdi_i = 0;

    const char* arg    = context.commandArgsPlusMatch("JTAG_PORT=");
    JtagBridge* bridge = arg[0] ? new JtagBridge(std::atoi(arg + sizeof("+JTAG_PORT=") - 1)) : nullptr;

    while (!context.gotFinish()) {
        if (bridge) {
            bridge->step(top);
        }
        top.eval();
        if (!top.eventsPending()) {
            break;
        }
        context.time(top.nextTimeSlot());
    }

    top.final();
    context.statsPrintSummary();
    delete bridge;
    return 0;
}
