// sample2.asl - a DSDT for acpi_tools: processors, power resources, buffer fields, arithmetic, GPIO and SPI.
// SPDX-License-Identifier: GPL-3.0-or-later
DefinitionBlock ("", "DSDT", 2, "XSPE", "SAMPLE2", 0x00000002)
{
    Scope (\_PR)
    {
        Processor (CPU0, 0x00, 0x00000410, 0x06) {}
        Processor (CPU1, 0x01, 0x00000000, 0x00) {}
    }
    PowerResource (PWR0, 0x00, 0x0000)
    {
        Name (STAT, One)
        Method (_STA, 0, NotSerialized) { Return (STAT) }
        Method (_ON, 0, NotSerialized) { STAT = One }
        Method (_OFF, 0, NotSerialized) { STAT = Zero }
    }
    Scope (\_SB)
    {
        Name (BUF0, Buffer (0x10) { 0x01, 0x02, 0x03, 0x04 })
        CreateBitField (BUF0, 0x03, BIT0)
        CreateByteField (BUF0, One, BYT0)
        CreateWordField (BUF0, 0x02, WRD0)
        CreateQWordField (BUF0, 0x08, QWD0)
        CreateField (BUF0, 0x04, 0x0C, FLD0)
        Name (STR0, "hello")
        Event (EV00)
        Mutex (MX00, 0x03)
        Method (MATH, 2, NotSerialized)
        {
            Local0 = ((Arg0 * Arg1) - (Arg0 / 0x03))
            Local1 = ((Arg0 << 0x02) | (Arg1 >> One))
            Local2 = ((Arg0 & 0xFF) ^ ~Arg1)
            Local3 = (Arg0 % 0x07)
            Divide (Arg0, 0x05, Local4, Local5)
            Local6 = SizeOf (STR0)
            Local7 = DerefOf (Index (Package (0x02) { 0x0A, 0x0B }, One))
            If (((Local0 == Local1) || (Local2 != Local3)))
            {
                Local0++
            }
            ElseIf ((Local4 >= Local5))
            {
                Local0--
            }
            Else
            {
                Local0 = ToInteger (STR0)
            }
            Notify (\_SB.DEV1, 0x02)
            Signal (EV00)
            Sleep (0x0A)
            Stall (0x05)
            Return (Concatenate (ToHexString (Local0), STR0))
        }
        Device (DEV1)
        {
            Name (_ADR, 0x001F0003)
            Name (_PR0, Package (0x01) { PWR0 })
            Name (_CRS, ResourceTemplate ()
            {
                GpioInt (Edge, ActiveLow, ExclusiveAndWake, PullUp, 0x0000, "\\_SB.GPI0", 0x00, ResourceConsumer, ,) { 0x0012 }
                GpioIo (Exclusive, PullNone, 0x0000, 0x0000, IoRestrictionNone, "\\_SB.GPI0", 0x00, ResourceConsumer, ,) { 0x0003, 0x0004 }
                SpiSerialBusV2 (0x0001, PolarityLow, FourWireMode, 0x08, ControllerInitiated, 0x00989680, ClockPolarityLow, ClockPhaseFirst, "\\_SB.SPI0", 0x00, ResourceConsumer, , Exclusive, )
                DWordIO (ResourceProducer, MinFixed, MaxFixed, PosDecode, EntireRange, 0x00000000, 0x00000D00, 0x0000FFFF, 0x00000000, 0x0000F300, , , , TypeStatic, DenseTranslation)
                IRQ (Edge, ActiveLow, Shared, ) {3,4,5}
                DMA (Compatibility, NotBusMaster, Transfer8, ) {2}
                FixedIO (0x0060, 0x01, )
                Memory24 (ReadWrite, 0x0000, 0xFFFF, 0x0001, 0x0100, )
                Register (SystemIO, 0x08, 0x00, 0x0000000000000080, 0x01, )
            })
        }
    }
}
