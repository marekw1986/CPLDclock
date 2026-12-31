----------------------------------------------------------------------------------
-- DCF77Rx : DCF77 longwave time-signal receiver/decoder
--
-- Decodes only the fields your display actually uses (minutes, hours).
-- Date/weekday/month/year (bits 36-58) are intentionally NOT decoded to keep
-- resource usage low - if you want them later, extend the case statement in
-- the field-capture process the same way minutes/hours are done.
--
-- Validation performed before a result is ever offered to the outside world:
--   1) bit 0 must be '0', bit 20 must be '1', and exactly 59 bits must have
--      been received since the previous minute mark   (frame structure)
--   2) even parity over minute field and hour field   (per-frame integrity)
--   3) pulse width must fall in a sane window          (rejects glitches)
--   4) NEW frame time must equal PREVIOUS frame time + 1 minute, BCD-correct,
--      including hour/59->00 rollover                  (frame-to-frame check)
--
-- Only when all four hold, AND EnableDCF='1', does LoadPulse fire for one
-- Clk cycle together with valid MinuteOut/HourOut/SecReset.
--
-- ASSUMPTIONS - verify against your hardware and adjust the constants below:
--   * Clk is your existing F8ms tick (~8 ms period) from FDivider.
--   * DCFIn is ACTIVE HIGH during the "carrier low" part of each second
--     (this is the polarity most cheap DCF77 receiver modules use, but some
--     are inverted - check with a scope; invert DCFIn at the input if needed).
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity DCF77Rx is
	port (
		Clk       : in  STD_LOGIC;                     -- ~8ms tick (reuse F8ms)
		DCFIn     : in  STD_LOGIC;                     -- raw signal from receiver module
		EnableDCF : in  STD_LOGIC;                     -- '1' = allow updates to be offered
		MinuteOut : out STD_LOGIC_VECTOR(7 downto 0);  -- BCD: (7:4)=tens (3:0)=units
		HourOut   : out STD_LOGIC_VECTOR(7 downto 0);  -- BCD: (7:4)=tens (3:0)=units
		LoadPulse : out STD_LOGIC;                     -- 1-cycle pulse: load Minute/HourOut now
		SecReset  : out STD_LOGIC;                     -- 1-cycle pulse: seconds should be 0 now
		Locked    : out STD_LOGIC                      -- '1' once sync has been confirmed at least once
	);
end DCF77Rx;

architecture Behavioral of DCF77Rx is

	-- ===== tunable constants (units = Clk ticks, assuming Clk ~ 8ms) =====
	constant PULSE_MIN     : integer := 6;    -- ~48ms  - shorter than this = glitch
	constant PULSE_MAX     : integer := 30;   -- ~240ms - longer than this  = glitch
	constant PULSE_THRESH  : integer := 18;   -- ~144ms - splits 100ms(0) / 200ms(1)
	constant GAP_MINUTE    : integer := 150;  -- ~1.2s low period => next edge is bit0
	constant GAP_MAX_COUNT : integer := 255;  -- saturate

	-- ===== input synchronizer / debounce =====
	signal sync1, sync2   : STD_LOGIC := '0';
	signal debcnt         : unsigned(1 downto 0) := (others => '0');
	signal dcf_filt       : STD_LOGIC := '0';
	signal dcf_prev       : STD_LOGIC := '0';

	-- ===== pulse timing / bit decode =====
	signal pulsecnt       : unsigned(5 downto 0) := (others => '0');
	signal gapcnt         : unsigned(7 downto 0) := (others => '0');
	signal minute_pending : STD_LOGIC := '0';  -- gap threshold reached, arm bit0
	signal pending_bit0   : STD_LOGIC := '0';  -- latched at rising edge of a pulse
	signal is_bit0        : STD_LOGIC := '0';  -- this decoded bit IS bit index 0
	signal bitvalid       : STD_LOGIC := '0';  -- one-cycle strobe: bitval is fresh
	signal bitval         : STD_LOGIC := '0';
	signal glitch         : STD_LOGIC := '0';

	-- ===== bit-index driven field capture =====
	signal bitindex       : unsigned(5 downto 0) := (others => '0');
	signal minreg         : STD_LOGIC_VECTOR(6 downto 0) := (others => '0'); -- bits 21-27
	signal hourreg        : STD_LOGIC_VECTOR(5 downto 0) := (others => '0'); -- bits 29-34
	signal min_par_acc    : STD_LOGIC := '0';  -- running XOR over bits 21-28
	signal hour_par_acc   : STD_LOGIC := '0';  -- running XOR over bits 29-35
	signal bit0_ok        : STD_LOGIC := '0';
	signal start_ok       : STD_LOGIC := '0';
	signal len_ok         : STD_LOGIC;         -- bits 1..58 all seen

	-- ===== frame result / two-frame comparison =====
	signal frame_ok        : STD_LOGIC := '0';
	signal minreg8         : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
	signal hourreg8        : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
	signal prevmin         : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
	signal prevhour        : STD_LOGIC_VECTOR(7 downto 0) := (others => '0');
	signal have_prev       : STD_LOGIC := '0';
	signal consistent      : STD_LOGIC := '0';
	signal expected_min    : STD_LOGIC_VECTOR(7 downto 0);
	signal expected_hour   : STD_LOGIC_VECTOR(7 downto 0);
	signal locked_i        : STD_LOGIC := '0';

	-- BCD minute+1 (mod 60)
	function bcd_min_plus1(m : STD_LOGIC_VECTOR(7 downto 0)) return STD_LOGIC_VECTOR is
		variable u, t : integer range 0 to 15;
	begin
		u := to_integer(unsigned(m(3 downto 0)));
		t  := to_integer(unsigned(m(7 downto 4)));
		if u = 9 then
			u := 0;
			if t = 5 then
				t := 0;
			else
				t := t + 1;
			end if;
		else
			u := u + 1;
		end if;
		return std_logic_vector(to_unsigned(t,4)) & std_logic_vector(to_unsigned(u,4));
	end function;

	-- BCD hour+1 (mod 24)
	function bcd_hour_plus1(h : STD_LOGIC_VECTOR(7 downto 0)) return STD_LOGIC_VECTOR is
		variable u, t : integer range 0 to 15;
	begin
		u := to_integer(unsigned(h(3 downto 0)));
		t  := to_integer(unsigned(h(7 downto 4)));
		if t = 2 and u = 3 then
			u := 0; t := 0;
		elsif u = 9 then
			u := 0; t := t + 1;
		else
			u := u + 1;
		end if;
		return std_logic_vector(to_unsigned(t,4)) & std_logic_vector(to_unsigned(u,4));
	end function;

begin

	-- ===================== 1) input debounce =====================
	process(Clk)
	begin
		if rising_edge(Clk) then
			sync1 <= DCFIn;
			sync2 <= sync1;
			if sync2 = '1' then
				if debcnt /= "11" then debcnt <= debcnt + 1; end if;
			else
				if debcnt /= "00" then debcnt <= debcnt - 1; end if;
			end if;
			if debcnt = "11" then dcf_filt <= '1';
			elsif debcnt = "00" then dcf_filt <= '0';
			end if;
		end if;
	end process;

	-- ===================== 2) pulse timing + bit decode + gap/minute detect =====================
	process(Clk)
	begin
		if rising_edge(Clk) then
			dcf_prev  <= dcf_filt;
			bitvalid  <= '0';

			if dcf_filt = '1' and dcf_prev = '0' then
				-- rising edge: a pulse starts
				pulsecnt     <= (others => '0');
				pending_bit0 <= minute_pending;
				minute_pending <= '0';
			elsif dcf_filt = '1' then
				if pulsecnt /= 63 then pulsecnt <= pulsecnt + 1; end if;
			end if;

			if dcf_filt = '0' and dcf_prev = '1' then
				-- falling edge: pulse just ended -> we know its width, decode it
				bitvalid <= '1';
				is_bit0  <= pending_bit0;
				if to_integer(pulsecnt) >= PULSE_MIN and to_integer(pulsecnt) <= PULSE_MAX then
					glitch <= '0';
					if to_integer(pulsecnt) >= PULSE_THRESH then
						bitval <= '1';
					else
						bitval <= '0';
					end if;
				else
					glitch <= '1';
					bitval <= '0';
				end if;
				gapcnt <= (others => '0'); -- start timing the following low period
			elsif dcf_filt = '0' then
				if gapcnt /= GAP_MAX_COUNT then gapcnt <= gapcnt + 1; end if;
				if to_integer(gapcnt) = GAP_MINUTE then
					minute_pending <= '1';
				end if;
			end if;
		end if;
	end process;

	-- ===================== 3) field capture, keyed by bit index =====================
	process(Clk)
	begin
		if rising_edge(Clk) then
			if bitvalid = '1' then
				if is_bit0 = '1' then
					bitindex  <= to_unsigned(1, bitindex'length);
					bit0_ok   <= not bitval;      -- bit0 must be '0'
					start_ok  <= '0';
					min_par_acc  <= '0';
					hour_par_acc <= '0';
				else
					case to_integer(bitindex) is
						when 20 =>
							start_ok <= bitval;    -- bit20 must be '1'
						when 21 =>
							minreg <= bitval & minreg(6 downto 1);
							min_par_acc <= bitval;
						when 22 to 27 =>
							minreg <= bitval & minreg(6 downto 1);
							min_par_acc <= min_par_acc xor bitval;
						when 28 =>
							min_par_acc <= min_par_acc xor bitval; -- should settle to '0'
						when 29 =>
							hourreg <= bitval & hourreg(5 downto 1);
							hour_par_acc <= bitval;
						when 30 to 34 =>
							hourreg <= bitval & hourreg(5 downto 1);
							hour_par_acc <= hour_par_acc xor bitval;
						when 35 =>
							hour_par_acc <= hour_par_acc xor bitval; -- should settle to '0'
						when others =>
							null; -- date/weekday/month/year: not decoded
					end case;
					if bitindex /= 63 then
						bitindex <= bitindex + 1;
					end if;
				end if;

				if glitch = '1' then
					bit0_ok  <= '0';   -- force this frame to fail if any bit was out of spec
				end if;
			end if;
		end if;
	end process;

	-- ===================== 4) frame finalize + two-frame consistency check =====================
	len_ok   <= '1' when bitindex = 59 else '0';
	minreg8  <= '0' & minreg;
	hourreg8 <= "00" & hourreg;

	expected_min  <= bcd_min_plus1(prevmin);
	expected_hour <= prevhour when prevmin /= x"59" else bcd_hour_plus1(prevhour);

	process(Clk)
	begin
		if rising_edge(Clk) then
			LoadPulse <= '0';
			SecReset  <= '0';

			if bitvalid = '1' and is_bit0 = '1' then
				-- this edge starts a new frame => the PREVIOUS frame is now complete
				frame_ok <= bit0_ok and start_ok and len_ok and (not min_par_acc) and (not hour_par_acc);

				if (bit0_ok and start_ok and len_ok and (not min_par_acc) and (not hour_par_acc)) = '1' then
					if have_prev = '1' then
						if (minreg8 = expected_min) and (hourreg8 = expected_hour) then
							consistent <= '1';
							if EnableDCF = '1' then
								MinuteOut <= minreg8;
								HourOut   <= hourreg8;
								LoadPulse <= '1';
								SecReset  <= '1';
								locked_i  <= '1';
							end if;
						else
							consistent <= '0';
						end if;
					end if;
					prevmin   <= minreg8;
					prevhour  <= hourreg8;
					have_prev <= '1';
				else
					-- corrupt frame: don't trust chain, require two clean frames again
					have_prev  <= '0';
					consistent <= '0';
				end if;
			end if;
		end if;
	end process;

	Locked <= locked_i;

end Behavioral;
