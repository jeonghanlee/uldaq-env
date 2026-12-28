// Client for the analog input configuration writes of a network TC32.
//
// Reads one command per line from standard input and answers every command with one line on
// standard output. Every answer carries the error code that the public API call returned.
//
//   descriptor HOST PORT IFC   -> descriptor ERROR
//   create                     -> create ERROR
//   connect                    -> connect ERROR
//   settc CHANNEL VALUE        -> settc ERROR          AI_CFG_CHAN_TC_TYPE
//   gettc CHANNEL              -> gettc ERROR VALUE
//   setchan CHANNEL VALUE      -> setchan ERROR        AI_CFG_CHAN_TYPE
//   getchan CHANNEL            -> getchan ERROR VALUE
//   disconnect                 -> disconnect ERROR
//   release                    -> release ERROR
//   quit                       -> exits with status 0

#include <string.h>

#include <iostream>
#include <sstream>
#include <string>

#include "uldaq.h"

static bool itemOf(const std::string& command, AiConfigItem* item)
{
	if(command == "settc" || command == "gettc")
		*item = AI_CFG_CHAN_TC_TYPE;
	else if(command == "setchan" || command == "getchan")
		*item = AI_CFG_CHAN_TYPE;
	else
		return false;

	return true;
}

int main()
{
	DaqDeviceDescriptor descriptor;
	DaqDeviceHandle handle = 0;
	bool haveDescriptor = false;
	std::string line;

	memset(&descriptor, 0, sizeof(descriptor));

	while(std::getline(std::cin, line))
	{
		std::istringstream words(line);
		std::string command;
		std::ostringstream out;
		AiConfigItem item;

		words >> command;

		if(command == "descriptor")
		{
			std::string host, ifc;
			unsigned int port = 0;

			words >> host >> port >> ifc;

			UlError err = ulGetNetDaqDeviceDescriptor(host.c_str(), (unsigned short) port, ifc.c_str(), &descriptor, 2.0);
			haveDescriptor = (err == ERR_NO_ERROR);
			out << "descriptor " << err;
		}
		else if(command == "create")
		{
			handle = haveDescriptor ? ulCreateDaqDevice(descriptor) : 0;
			out << "create " << (handle ? 0 : 1);
		}
		else if(command == "connect")
		{
			out << "connect " << ulConnectDaqDevice(handle);
		}
		else if(itemOf(command, &item))
		{
			unsigned int channel = 0;
			long long value = 0;

			words >> channel;

			if(command == "settc" || command == "setchan")
			{
				words >> value;
				out << command << " " << ulAISetConfig(handle, item, channel, value);
			}
			else
			{
				UlError err = ulAIGetConfig(handle, item, channel, &value);
				out << command << " " << err << " " << value;
			}
		}
		else if(command == "disconnect")
		{
			out << "disconnect " << ulDisconnectDaqDevice(handle);
		}
		else if(command == "release")
		{
			out << "release " << ulReleaseDaqDevice(handle);
			handle = 0;
		}
		else if(command == "quit")
		{
			return 0;
		}
		else
		{
			out << "error unknown-command";
		}

		std::cout << out.str() << std::endl;
	}

	return 0;
}
