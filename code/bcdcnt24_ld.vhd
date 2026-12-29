----------------------------------------------------------------------------------
-- bcdcnt24_ld : synchronous BCD 00..23 counter with count enable and parallel
-- load. Same interface and timing rules as bcdcnt60_ld.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity bcdcnt24_ld is
	port (
		clk     : in  STD_LOGIC;
		ce      : in  STD_LOGIC;
		load    : in  STD_LOGIC;
		loadval : in  STD_LOGIC_VECTOR(7 downto 0); -- (7:4)=tens_d 0-2, (3:0)=ones_d 0-9
		clkout  : out STD_LOGIC;
		val     : out STD_LOGIC_VECTOR(7 downto 0)
	);
end bcdcnt24_ld;

architecture Behavioral of bcdcnt24_ld is
	signal ones_d, tens_d : unsigned(3 downto 0) := (others => '0');
	signal tc : STD_LOGIC;
begin
	tc <= '1' when (ones_d = 3 and tens_d = 2) else '0';

	process(clk)
	begin
		if rising_edge(clk) then
			if load = '1' then
				ones_d <= unsigned(loadval(3 downto 0));
				tens_d  <= unsigned(loadval(7 downto 4));
			elsif ce = '1' then
				if tc = '1' then
					ones_d <= (others => '0');
					tens_d  <= (others => '0');
				elsif ones_d = 9 then
					ones_d <= (others => '0');
					tens_d  <= tens_d + 1;
				else
					ones_d <= ones_d + 1;
				end if;
			end if;
		end if;
	end process;

	val    <= std_logic_vector(tens_d) & std_logic_vector(ones_d);
	clkout <= ce and tc and not load;
end Behavioral;
