----------------------------------------------------------------------------------
-- bcdcnt60_ld : synchronous BCD 00..59 counter with count enable and parallel
-- load. Used for both seconds and minutes.
--
-- All counters run on one common clock (F8ms); "ce" is a one-clock enable
-- pulse that advances the counter, "clkout" is a combinational carry that is
-- high for the clock in which the counter wraps 59 -> 00 (feed it into the
-- next counter's ce).
--
-- load has priority over counting and suppresses the carry.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity bcdcnt60_ld is
	port (
		clk     : in  STD_LOGIC;
		ce      : in  STD_LOGIC;
		load    : in  STD_LOGIC;
		loadval : in  STD_LOGIC_VECTOR(7 downto 0); -- (7:4)=tens_d 0-5, (3:0)=ones_d 0-9
		clkout  : out STD_LOGIC;
		val     : out STD_LOGIC_VECTOR(7 downto 0)
	);
end bcdcnt60_ld;

architecture Behavioral of bcdcnt60_ld is
	signal ones_d, tens_d : unsigned(3 downto 0) := (others => '0');
	signal tc : STD_LOGIC;
begin
	tc <= '1' when (ones_d = 9 and tens_d = 5) else '0';

	process(clk)
	begin
		if rising_edge(clk) then
			if load = '1' then
				ones_d <= unsigned(loadval(3 downto 0));
				tens_d  <= unsigned(loadval(7 downto 4));
			elsif ce = '1' then
				if ones_d = 9 then
					ones_d <= (others => '0');
					if tens_d = 5 then
						tens_d <= (others => '0');
					else
						tens_d <= tens_d + 1;
					end if;
				else
					ones_d <= ones_d + 1;
				end if;
			end if;
		end if;
	end process;

	val    <= std_logic_vector(tens_d) & std_logic_vector(ones_d);
	clkout <= ce and tc and not load;
end Behavioral;
