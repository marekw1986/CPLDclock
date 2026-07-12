----------------------------------------------------------------------------------
-- bcdcnt24_ld : same behaviour as your existing bcdcnt24, plus a synchronous
-- parallel load input. Use this in place of bcdcnt24 for "hourcount".
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity bcdcnt24_ld is
	port (
		clkin   : in  STD_LOGIC;
		rst     : in  STD_LOGIC;
		load    : in  STD_LOGIC;
		loadval : in  STD_LOGIC_VECTOR(7 downto 0); -- (7:4)=tens 0-2, (3:0)=units 0-9
		clkout  : out STD_LOGIC;
		val     : out STD_LOGIC_VECTOR(7 downto 0)
	);
end bcdcnt24_ld;

architecture Behavioral of bcdcnt24_ld is
	signal units, tens : unsigned(3 downto 0) := (others => '0');
	signal co : STD_LOGIC := '0';
begin
	process(clkin, rst)
	begin
		if rst = '1' then
			units <= (others => '0');
			tens  <= (others => '0');
			co    <= '0';
		elsif rising_edge(clkin) then
			co <= '0';
			if load = '1' then
				units <= unsigned(loadval(3 downto 0));
				tens  <= unsigned(loadval(7 downto 4));
			elsif tens = 2 and units = 3 then
				units <= (others => '0');
				tens  <= (others => '0');
				co    <= '1';
			elsif units = 9 then
				units <= (others => '0');
				tens  <= tens + 1;
			else
				units <= units + 1;
			end if;
		end if;
	end process;

	val    <= std_logic_vector(tens) & std_logic_vector(units);
	clkout <= co;
end Behavioral;
