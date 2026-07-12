----------------------------------------------------------------------------------
-- bcdcnt60_ld : same behaviour as your existing bcdcnt60, plus a synchronous
-- parallel load input. Use this in place of bcdcnt60 for "mincount" only -
-- "seccount" doesn't need arbitrary load, it's handled via the existing
-- rst/secrst path instead (see clock_dcf.vhd).
--
-- load has priority over normal counting on the same clkin edge.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity bcdcnt60_ld is
	port (
		clkin   : in  STD_LOGIC;
		rst     : in  STD_LOGIC;
		load    : in  STD_LOGIC;
		loadval : in  STD_LOGIC_VECTOR(7 downto 0); -- (7:4)=tens 0-5, (3:0)=units 0-9
		clkout  : out STD_LOGIC;
		val     : out STD_LOGIC_VECTOR(7 downto 0)
	);
end bcdcnt60_ld;

architecture Behavioral of bcdcnt60_ld is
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
			elsif units = 9 then
				units <= (others => '0');
				if tens = 5 then
					tens <= (others => '0');
					co   <= '1';
				else
					tens <= tens + 1;
				end if;
			else
				units <= units + 1;
			end if;
		end if;
	end process;

	val    <= std_logic_vector(tens) & std_logic_vector(units);
	clkout <= co;
end Behavioral;
