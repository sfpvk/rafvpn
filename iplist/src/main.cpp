#include <iostream>
#include <string>
#include <cstdint>
#include <sstream>
#include <fstream>
#include <stdexcept>
#include <cmath>
#include <format>
#include <type_traits>
#include <boost/icl/interval_set.hpp>
#include <boost/icl/separate_interval_set.hpp>

using address_t = uint64_t;
using interval_set_t = boost::icl::interval_set<address_t>;
using interval_separate_set_t = boost::icl::separate_interval_set<address_t>;
using interval_t = boost::icl::discrete_interval<address_t>;


std::pair<address_t, address_t> to_addresst(const std::string &str)
{
	int a, b, c, d, e;
	if (str.find('/') != std::string::npos) {
		if (std::sscanf(str.c_str(), "%d.%d.%d.%d/%d",
					&a, &b, &c, &d, &e) != 5
				||  a < 0  ||  a > 255
				||  b < 0  ||  b > 255
				||  c < 0  ||  c > 255
				||  d < 0  ||  d > 255
				||  e < 0  ||  e > 32) {
			throw std::invalid_argument(str);
		}
	}
	else {
		e = 32;
		if (std::sscanf(str.c_str(), "%d.%d.%d.%d",
					&a, &b, &c, &d) != 4
				||  a < 0  ||  a > 255
				||  b < 0  ||  b > 255
				||  c < 0  ||  c > 255
				||  d < 0  ||  d > 255) {
			throw std::invalid_argument(str);
		}
	}
	address_t full_mask = ~address_t(0) >> (sizeof(address_t)*8-32);
	address_t net_mask = (~address_t(0) << (32-e)) & full_mask;
	address_t host_mask = ~net_mask & full_mask;
	address_t net = static_cast<address_t>(a << 24 | b << 16 | c << 8 | d)
		& net_mask;
	address_t last = (net | host_mask) + 1;

	return {net, last};
}

std::string from_addresst(address_t address, int prefix)
{
	address_t full_mask = ~address_t(0) >> (sizeof(address_t)*8-32);
	address_t net_mask = (~address_t(0) << (32-prefix)) & full_mask;
	unsigned octet_mask = (1u << 8) - 1;
	address &= net_mask;
	return std::format("{}.{}.{}.{}/{}",
			address >> 24 & octet_mask,
			address >> 16 & octet_mask,
			address >> 8 & octet_mask,
			address & octet_mask,
			prefix);
}

template <typename T>
void interval_to_networks(const interval_t &interval,
		std::vector<T> &o_buf)
{
	address_t pos = interval.lower();
	address_t end = interval.upper();

	auto zero_space_size = [&]()->int {
		int sz = 0;
		for (;  sz < 32;  ++sz)
			if (pos & (address_t(1) << sz))
				break;
		return sz;
	};
	auto net_prefix = [&](address_t &o_net_size)->int {
		int zero_cnt = zero_space_size();
		for (;  zero_cnt >= 0;  --zero_cnt) {
			o_net_size = std::exp2(static_cast<double>(zero_cnt));
			if (o_net_size <= end-pos)
				return 32-zero_cnt;
		}
		throw std::logic_error("must be unreachable");
	};

	while (pos != end) {
		address_t o_net_size;
		int prefix = net_prefix(o_net_size);
		if constexpr (std::is_same_v<T, std::string>)
			o_buf.push_back(from_addresst(pos, prefix));
		else
			o_buf.push_back(interval_t::right_open(pos, pos+o_net_size));
		pos += o_net_size;
	}
}

interval_set_t create_interval_set_base(auto &ist)
{
	interval_set_t result;
	std::string line;
	while (std::getline(ist, line)) {
		if (line.empty())
			continue;
		auto [start, end] = to_addresst(line);
		result.add(interval_t::right_open(start, end));
	}
	return result;
}

interval_set_t create_interval_set(const std::string &str)
{
	std::istringstream sstr(str);
	return create_interval_set_base(sstr);
}

interval_set_t create_interval_set(const char *file_name)
{
	std::ifstream file(file_name);
	if (! file.is_open())
		throw std::invalid_argument("error when opening file");
	return create_interval_set_base(file);
}

void networks_to_file(const char *file_name,
		const std::vector<std::string> &networks)
{
	std::ofstream file(file_name);
	if (! file.is_open())
		throw std::invalid_argument("error when opening file");

	for (const std::string &net : networks) {
		file << net << '\n';
	}
}

void help()
{
	std::cerr <<
	R"(	-b file with blocked ips
	-r file with ru networks
	-s server ip address. It will be excluded from AllowedIPs)";
}

std::string no_public_networks(R"(
	0.0.0.0/8
	10.0.0.0/8
	100.64.0.0/10
	127.0.0.0/8
	169.254.0.0/16
	172.16.0.0/12
	192.0.0.0/24
	192.0.2.0/24
	192.88.99.0/24
	192.168.0.0/16
	198.18.0.0/15
	198.51.100.0/24
	203.0.113.0/24
	224.0.0.0/4
	240.0.0.0/4
)");


int main(int argc, char **argv)
{
	std::string blocked_list_file;
	std::string ru_list_file;
	std::string server_ip;
	bool show_help = false;

	for (int opt; (opt = getopt(argc, argv, "b:r:s:h")) != -1;)
	{
		switch (opt) {
		case 'b':
			blocked_list_file = optarg;
			break;
		case 'r':
			ru_list_file = optarg;
			break;
		case 's':
			server_ip = optarg;
			break;
		case 'h':
			show_help = true;
			break;
		default:;
			std::cerr << "Uknown flag, exit\n";
			return 1;
		}
	}

	if (show_help) {
		help();
		return 0;
	}

	if (blocked_list_file.empty() || ru_list_file.empty()
			||  server_ip.empty())
	{
		std::cerr << "Error: -b, -r and -s are required\n";
		return 1;
	}

	interval_set_t no_public_networks_list =
		create_interval_set(no_public_networks);

	interval_set_t server_ip_list =
		create_interval_set(server_ip);

	interval_set_t blocked_list =
		create_interval_set(blocked_list_file.c_str());

	interval_set_t ru_list = create_interval_set(ru_list_file.c_str());
	ru_list -= no_public_networks_list;
	ru_list += server_ip_list;

	interval_separate_set_t no_ru_list;
	if (true) {
		interval_set_t unsplit_no_ru_list =
			create_interval_set(std::string("0.0.0.0/0"));
		unsplit_no_ru_list -= ru_list;
		unsplit_no_ru_list -= no_public_networks_list;

		std::vector<interval_t> no_ru_intervals;
		for (const auto &i : unsplit_no_ru_list) {
			interval_to_networks(i, no_ru_intervals);
			for (const auto &k : no_ru_intervals)
				no_ru_list.add(k);
			no_ru_intervals.clear();
		}
	}

	if (true) {
		std::vector<std::string> no_ru_list_str;
		for (const auto &i : no_ru_list)
			interval_to_networks(i, no_ru_list_str);
		if (no_ru_list_str.size() != no_ru_list.iterative_size())
			throw std::logic_error("");
		networks_to_file("no_ru", no_ru_list_str);
	}

	if (true) {
		interval_separate_set_t allowed_list;
		for (const auto &seg : no_ru_list)
			if (auto i = blocked_list.find(seg);  i != blocked_list.end())
				allowed_list.add(seg);

		std::vector<std::string> allowed_list_str;
		for (const auto &i : allowed_list)
			interval_to_networks(i, allowed_list_str);
		networks_to_file("AllowedIPs", allowed_list_str);
	}

	if (true) {
		std::vector<std::string> ru_list_str;
		for (const auto &i : ru_list)
			interval_to_networks(i, ru_list_str);
		networks_to_file("ru_ipv4_list", ru_list_str);
	}

    return 0;
}
