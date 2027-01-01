library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- TEST: 1 buttons and midnight  2 clean DCF77  3 parity error, then recovery
--       4 long pulses (130/230 ms)  5 short pulses (70/165 ms)  6 set mode blocks DCF77
entity clock_tb is generic (TEST : integer := 1); end clock_tb;

architecture tb of clock_tb is
	component clock port (
		MainClk, KEY1, KEY2, KEY3, KEY4, DCF : in STD_LOGIC;
		DIG0, DIG1, DIG2, DIG3 : out STD_LOGIC_VECTOR(7 DOWNTO 0));
	end component;
	constant HALF : time := 15258789 ps;
	signal clk, dcf : STD_LOGIC := '0';
	signal k1, k2, k3, k4 : STD_LOGIC := '1';   -- keys pull low when pressed
	signal d0, d1, d2, d3 : STD_LOGIC_VECTOR(7 DOWNTO 0);
	signal done : boolean := false;
	signal mark : time := 0 ns;                 -- last true minute mark
	signal marks : integer := 0;
	signal tick : time := 0 ns;                 -- last seconds tick (falling dot)

	function dig(s : STD_LOGIC_VECTOR(7 downto 0)) return integer is
	begin
		case s(6 downto 0) is
			when "0111111" => return 0; when "0000110" => return 1;
			when "1011011" => return 2; when "1001111" => return 3;
			when "1100110" => return 4; when "1101101" => return 5;
			when "1111101" => return 6; when "0000111" => return 7;
			when "1111111" => return 8; when "1101111" => return 9;
			when "0000000" => return -1; when others => return -9;
		end case;
	end function;

	function frame(h, m : integer; bad : boolean) return STD_LOGIC_VECTOR is
		variable f : STD_LOGIC_VECTOR(0 to 58) := (others => '0');
		variable u : unsigned(3 downto 0);
		variable p : STD_LOGIC;
	begin
		f(18) := '1'; f(20) := '1';
		u := to_unsigned(m mod 10, 4); for i in 0 to 3 loop f(21+i) := u(i); end loop;
		u := to_unsigned(m / 10, 4);   for i in 0 to 2 loop f(25+i) := u(i); end loop;
		p := '0'; for i in 21 to 27 loop p := p xor f(i); end loop; f(28) := p;
		if bad then f(28) := not p; end if;
		u := to_unsigned(h mod 10, 4); for i in 0 to 3 loop f(29+i) := u(i); end loop;
		u := to_unsigned(h / 10, 4);   for i in 0 to 1 loop f(33+i) := u(i); end loop;
		p := '0'; for i in 29 to 34 loop p := p xor f(i); end loop; f(35) := p;
		f(36) := '1'; f(42) := '1'; f(45) := '1'; f(50) := '1'; f(58) := '1';
		return f;
	end function;
begin
	dut : clock port map (MainClk => clk, KEY1 => k1, KEY2 => k2, KEY3 => k3, KEY4 => k4,
		DCF => dcf, DIG0 => d0, DIG1 => d1, DIG2 => d2, DIG3 => d3);

	clkgen : process begin
		while not done loop clk <= '0'; wait for HALF; clk <= '1'; wait for HALF; end loop;
		wait;
	end process;

	tk : process(d1(7)) begin if falling_edge(d1(7)) then tick <= now; end if; end process;

	-- transmitter: starts at 23:57:50
	tx : process
		variable h : integer := 23; variable m, s : integer;
		variable f : STD_LOGIC_VECTOR(0 to 58);
		variable t, w : time; variable n : integer := 0;
	begin
		if TEST = 1 then wait; end if;
		m := 57; s := 50; wait for 333 ms; f := (others => '0'); f(58) := '1';
		while not done loop
			t := now;
			if s < 59 then
				if f(s) = '1' then
					w := 200 ms; if TEST = 4 then w := 230 ms; elsif TEST = 5 then w := 165 ms; end if;
				else
					w := 100 ms; if TEST = 4 then w := 130 ms; elsif TEST = 5 then w := 70 ms; end if;
				end if;
				dcf <= '1'; wait for w; dcf <= '0';
			end if;
			wait for t + 1 sec - now;
			s := s + 1;
			if s = 60 then
				s := 0; m := m + 1;
				if m = 60 then m := 0; h := (h + 1) mod 24; end if;
				n := n + 1; mark <= now; marks <= n;
				if m = 59 then f := frame((h + 1) mod 24, 0, TEST = 3 and n = 2);
				else f := frame(h, m + 1, TEST = 3 and n = 2); end if;
			end if;
		end loop;
		wait;
	end process;

	main : process
		variable errs : integer := 0; variable t : time;
		procedure show(what : string; a, b, c, d : integer) is
		begin
			if dig(d0) = a and dig(d1) = b and dig(d2) = c and dig(d3) = d then
				report "PASS " & what;
			else
				errs := errs + 1;
				report "FAIL " & what & ": shows " & integer'image(dig(d0)) & " " & integer'image(dig(d1))
					& " " & integer'image(dig(d2)) & " " & integer'image(dig(d3)) severity error;
			end if;
		end procedure;
		procedure ok(what : string; c : boolean) is
		begin
			if c then report "PASS " & what;
			else errs := errs + 1; report "FAIL " & what severity error; end if;
		end procedure;
	begin
		wait for 200 ms;
		if TEST = 1 then
			show("seconds view at power-up", -1, -1, 0, 0);
			wait until falling_edge(d1(7)); t := now;
			wait until falling_edge(d1(7));
			report "one second lasts " & time'image(now - t);
			ok("second length", now - t > 999999 us and now - t < 1000001 us);
			wait for 50 ms; show("two seconds counted", -1, -1, 0, 2);
			k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms; show("KEY1 shows hours and minutes", 0, 0, 0, 0);
			k2 <= '0'; wait for 60 ms; k2 <= '1'; wait for 60 ms;
			for i in 1 to 23 loop k3 <= '0'; wait for 60 ms; k3 <= '1'; wait for 60 ms; end loop;
			show("KEY3 sets hours", 2, 3, 0, 0);
			for i in 1 to 59 loop k4 <= '0'; wait for 60 ms; k4 <= '1'; wait for 60 ms; end loop;
			show("KEY4 sets minutes", 2, 3, 5, 9);
			k4 <= '0'; wait for 60 ms; k4 <= '1'; wait for 60 ms; show("minutes wrap, hours stay", 2, 3, 0, 0);
			for i in 1 to 59 loop k4 <= '0'; wait for 60 ms; k4 <= '1'; wait for 60 ms; end loop;
			k3 <= '0'; wait for 60 ms; k3 <= '1'; wait for 60 ms; show("hours wrap", 0, 0, 5, 9);
			for i in 1 to 23 loop k3 <= '0'; wait for 60 ms; k3 <= '1'; wait for 60 ms; end loop;
			t := now; k2 <= '0'; wait for 60 ms; k2 <= '1'; wait for 60 ms;              -- leaves set mode, seconds to 00
			wait for 57 sec; show("still 23:59 after 57 s", 2, 3, 5, 9);
			wait for 5 sec; show("midnight rollover", 0, 0, 0, 0);
			k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms; report "seconds view reads " & integer'image(dig(d2)) & integer'image(dig(d3));
			ok("seconds small after rollover", dig(d2) = 0 and dig(d3) <= 4);
		elsif TEST = 6 then
			k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms; k2 <= '0'; wait for 60 ms; k2 <= '1'; wait for 60 ms;
			if marks < 3 then wait until marks = 3; end if; wait for mark + 500 ms - now; show("no DCF77 load in set mode", 0, 0, 0, 0);
			ok("not locked in set mode", d0(7) = '0');
			k2 <= '0'; wait for 60 ms; k2 <= '1'; wait for 60 ms;
			if marks < 4 then wait until marks = 4; end if; wait for mark + 500 ms - now; show("loads 00:01 after leaving set mode", 0, 0, 0, 1);
		else
			k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms;
			if marks < 2 then wait until marks = 2; end if; wait for mark + 500 ms - now; ok("not locked after one frame", d0(7) = '0');
			if TEST = 3 then
				if marks < 3 then wait until marks = 3; end if; wait for mark + 500 ms - now; ok("bad parity frame refused", d0(7) = '0');
				if marks < 4 then wait until marks = 4; end if; wait for mark + 500 ms - now; ok("still waiting for second good frame", d0(7) = '0');
				if marks < 5 then wait until marks = 5; end if; wait for mark + 500 ms - now; show("recovers at 00:02", 0, 0, 0, 2);
				ok("locked", d0(7) = '1');
			else
				if marks < 3 then wait until marks = 3; end if; wait for mark + 500 ms - now; show("loads 00:00 across midnight", 0, 0, 0, 0);
				ok("locked", d0(7) = '1');
				if marks < 3 then wait until marks = 3; end if; wait for mark + 1500 ms - now;
				report "seconds tick minus true second: " & time'image(tick - mark - 1 sec);
				ok("tick within 50 ms of true second", abs(tick - mark - 1 sec) < 50 ms);
				if marks < 3 then wait until marks = 3; end if; wait for mark + 9500 ms - now; k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms;
				if marks < 3 then wait until marks = 3; end if; wait for mark + 10500 ms - now; show("seconds read 10", -1, -1, 1, 0);
				k1 <= '0'; wait for 60 ms; k1 <= '1'; wait for 60 ms;
				if marks < 3 then wait until marks = 3; end if; wait for mark + 59500 ms - now; show("00:00 to the end of the minute", 0, 0, 0, 0);
				if marks < 4 then wait until marks = 4; end if; wait for mark + 500 ms - now; show("00:01 next", 0, 0, 0, 1);
			end if;
		end if;
		report "TEST " & integer'image(TEST) & " DONE, failures: " & integer'image(errs);
		done <= true; wait;
	end process;
end tb;
