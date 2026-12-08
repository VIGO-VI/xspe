/*
 * asl20.asl - ASL for acpi_tools: acpiasm's AML of it and iasl's (-oa) are compared byte for byte.
 * SPDX-License-Identifier: GPL-3.0-or-later
 * One of each kind of what src/lib/acpi/aslread.lisp reads: ASL 2.0 operators and assignments, the legacy
 * operators, data, fields, named objects, and the resource descriptor macros.
 */
DefinitionBlock ("", "SSDT", 2, "XSPE", "ASL20", 0x00000003)
{
    External (\_SB.PCI0, DeviceObj)
    External (\_SB.EXT1, MethodObj, IntObj, {IntObj, IntObj})
    External (\_SB.EXT2, IntObj)

    Scope (\_SB)
    {
        Name (INT0, 0x12345678)
        Name (INT1, 0x123456789A)
        Name (STR0, "a \"quoted\"\tstring\n")
        Name (BUF0, Buffer (0x08) {0x01, 0x02, 0x03})
        Name (BUF1, Buffer () {0x0A, 0x0B, 0x0C, 0x0D})
        Name (BUF2, Buffer () {"text"})
        Name (BUF3, Buffer (Zero) {})
        Name (PKG0, Package () {One, "two", Package (0x02) {0x03, INT0}, BUF0})
        Name (PKG1, Package (0x0100) {One})
        Name (UUID, ToUUID ("e5c937d0-3553-4d7a-9117-ea4d19c3434d"))
        Name (UNIC, Unicode ("ab"))
        Name (EIS0, EISAID ("PNP0C0A"))
        Name (BIG0, Ones)
        OperationRegion (OPR0, SystemMemory, 0xFED00000, 0x0400)
        OperationRegion (OPR1, SystemIO, 0x0510, 0x10)
        OperationRegion (OPR2, PCI_Config, Zero, 0x0100)
        OperationRegion (OPR3, EmbeddedControl, Zero, 0xFF)
        OperationRegion (OPR4, GenericSerialBus, Zero, 0x0100)
        DataTableRegion (DTR0, "FACP", "", "")
        Field (OPR0, DWordAcc, NoLock, Preserve)
        {
            FLD0,   32,
            Offset (0x08),
            FLD1,   8,
                ,   4,
            FLD2,   4,
            AccessAs (ByteAcc, 0x00),
            FLD3,   8
        }
        Field (OPR1, ByteAcc, Lock, WriteAsZeros)
        {
            IDX0,   8,
            DAT0,   8
        }
        IndexField (IDX0, DAT0, ByteAcc, NoLock, WriteAsOnes)
        {
            IF00,   8,
            IF01,   16
        }
        BankField (OPR1, IDX0, 0x02, ByteAcc, NoLock, Preserve)
        {
            Offset (0x04),
            BK00,   8
        }
        Name (I2CR, ResourceTemplate ()
        {
            I2cSerialBus (0x0050, ControllerInitiated, 0x00061A80, AddressingMode7Bit, "\\_SB.I2C0", 0x00, ResourceConsumer, , )
        })
        Field (OPR4, BufferAcc, NoLock, Preserve)
        {
            Connection (I2CR),
            AccessAs (BufferAcc, AttribBytes (0x10)),
            SB00,   8,
            AccessAs (BufferAcc, AttribQuick),
            SB01,   8
        }
        Mutex (MTX0, 0x00)
        Event (EVT0)
        Alias (INT0, ALI0)
        Processor (CPU0, 0x01, 0x00000410, 0x06) {}
        PowerResource (PWR0, 0x00, 0x0000)
        {
            Method (_STA, 0, NotSerialized) { Return (One) }
        }
        ThermalZone (TZ00)
        {
            Method (_TMP, 0, Serialized) { Return (0x0BB8) }
        }

        Device (DEV0)
        {
            Name (_HID, EisaId ("PNP0C02"))
            Name (_UID, 0x05)
            Name (_CRS, ResourceTemplate ()
            {
                IO (Decode16, 0x0070, 0x0070, 0x01, 0x08, )
                IO (Decode10, 0x0080, 0x0090, 0x02, 0x04)
                FixedIO (0x0060, 0x01, )
                IRQNoFlags () {8}
                IRQ (Edge, ActiveHigh, Exclusive, ) {1,3,4}
                IRQ (Level, ActiveLow, SharedAndWake) {9}
                DMA (Compatibility, NotBusMaster, Transfer8, ) {2}
                FixedDMA (0x0001, 0x0002, Width16bit, )
                Memory24 (ReadWrite, 0x1000, 0x2000, 0x0010, 0x0100, )
                Memory32 (ReadOnly, 0x10000000, 0x20000000, 0x00001000, 0x00010000, )
                Memory32Fixed (ReadWrite, 0xFED00000, 0x00000400, )
                Register (SystemIO, 0x08, 0x00, 0x0000000000000510, 0x01, )
                Register (FFixedHW, 0x40, 0x00, 0x0000000000000000, 0x04)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Shared, , , )
                {
                    0x00000009,
                    0x0000000A
                }
                Interrupt (ResourceProducer, Edge, ActiveLow, Exclusive, 0x01, "\\_SB.GPI0", )
                {
                    0x00000020
                }
                WordIO (ResourceProducer, MinFixed, MaxFixed, PosDecode, EntireRange,
                    0x0000, 0x0000, 0x0CF7, 0x0000, 0x0CF8, , , , TypeStatic, DenseTranslation)
                DWordIO (ResourceProducer, MinFixed, MaxFixed, PosDecode, ISAOnlyRanges,
                    0x00000000, 0x00000D00, 0x0000FFFF, 0x00000000, 0x0000F300, , , , TypeTranslation, SparseTranslation)
                WordBusNumber (ResourceProducer, MinFixed, MaxFixed, PosDecode,
                    0x0000, 0x0000, 0x00FF, 0x0000, 0x0100, , , )
                DWordMemory (ResourceProducer, PosDecode, MinFixed, MaxFixed, Cacheable, ReadWrite,
                    0x00000000, 0x000A0000, 0x000BFFFF, 0x00000000, 0x00020000, , , , AddressRangeMemory, TypeStatic)
                DWordMemory (ResourceConsumer, SubDecode, MinNotFixed, MaxNotFixed, NonCacheable, ReadOnly,
                    0x00000000, 0xE0000000, 0xEFFFFFFF, 0x00000000, 0x10000000, 0x02, "\\_SB.PCI0", , AddressRangeReserved, TypeStatic)
                QWordMemory (ResourceProducer, PosDecode, MinFixed, MaxFixed, Prefetchable, ReadWrite,
                    0x0000000000000000, 0x0000000800000000, 0x0000000FFFFFFFFF, 0x0000000000000000, 0x0000000800000000, , , , AddressRangeNVS, TypeStatic)
                QWordIO (ResourceProducer, MinFixed, MaxFixed, PosDecode, NonISAOnlyRanges,
                    0x0000000000000000, 0x0000000000001000, 0x000000000000FFFF, 0x0000000000000000, 0x000000000000F000, , , , TypeStatic, DenseTranslation)
                DWordSpace (0xC0, ResourceConsumer, PosDecode, MinFixed, MaxFixed, 0x5A,
                    0x00000000, 0x00001000, 0x00001FFF, 0x00000000, 0x00001000, , , )
                StartDependentFn (0x01, 0x02)
                {
                    IO (Decode16, 0x03F8, 0x03F8, 0x01, 0x08, )
                    IRQNoFlags () {4}
                }
                StartDependentFnNoPri ()
                {
                    IO (Decode16, 0x02F8, 0x02F8, 0x01, 0x08, )
                }
                EndDependentFn ()
                GpioInt (Edge, ActiveLow, ExclusiveAndWake, PullUp, 0x0064, "\\_SB.GPI0", 0x00, ResourceConsumer, , )
                {
                    0x0012
                }
                GpioIo (Shared, PullNone, 0x0000, 0x0010, IoRestrictionOutputOnly, "\\_SB.GPI0", 0x00, ResourceConsumer, , )
                {
                    0x0001,
                    0x0002
                }
                SpiSerialBus (0x0001, PolarityLow, FourWireMode, 0x08, ControllerInitiated, 0x00989680,
                    ClockPolarityHigh, ClockPhaseSecond, "\\_SB.SPI0", 0x00, ResourceConsumer, , )
                I2cSerialBusV2 (0x001A, DeviceInitiated, 0x000186A0, AddressingMode10Bit, "\\_SB.I2C1", 0x00, ResourceConsumer, , Shared, )
            })
        }

        Method (ASL2, 2, Serialized, 3)
        {
            Name (LPKG, Package (0x03) {0x01, 0x02, 0x03})
            Local0 = Arg0 + Arg1
            Local1 = Arg0 - 0x10
            Local2 = Local0 * Local1
            Local3 = Local2 / 0x03
            Local4 = Local2 % 0x07
            Local5 = (Local0 << 0x02) | (Local1 >> One)
            Local6 = (Local0 & 0xFF) ^ ~Local1
            Local7 = LPKG [One]
            Local0 += 0x05
            Local1 -= One
            Local2 *= 0x02
            Local3 /= 0x04
            Local4 %= 0x03
            Local5 <<= One
            Local6 >>= 0x02
            Local7 &= 0x0F
            Local0 |= 0x80
            Local1 ^= 0xAA
            Local0++
            Local1--
            If (((Local0 == One) && (Local1 != 0x02)) || !(Local2 < Local3))
            {
                Local0 = (Local4 > 0x05)
            }
            ElseIf ((Local0 >= 0x0A) || (Local1 <= 0x0B))
            {
                Local0 = DerefOf (LPKG [0x02])
            }
            ElseIf (Arg0)
            {
                Noop
            }
            Else
            {
                Local0 = Zero
            }
            Return (Local0)
        }

        Method (LEGA, 1, NotSerialized)
        {
            Store (Arg0, Local0)
            Add (Local0, One, Local1)
            Store (Subtract (Local1, 0x02, ), Local0)
            Divide (Local1, 0x03, Local2, Local3)
            ShiftLeft (Local0, 0x04, Local4)
            And (Local0, 0x0F, Local5)
            NAnd (Local0, One, Local5)
            NOr (Local0, One, Local5)
            Not (Local0, Local6)
            FindSetLeftBit (Local0, Local7)
            FindSetRightBit (Local0, Local7)
            Concatenate ("ab", "cd", Local0)
            ConcatenateResTemplate (I2CR, I2CR, Local1)
            ToBuffer (Local0, Local1)
            ToDecimalString (0x10, Local1)
            ToHexString (0x10, Local1)
            ToInteger ("0x10", Local1)
            ToString (BUF0, Ones, Local1)
            Mid ("abcdef", One, 0x02, Local1)
            ToBCD (0x63, Local1)
            FromBCD (0x99, Local1)
            Store (SizeOf (STR0), Local2)
            Store (ObjectType (INT0), Local2)
            Store (RefOf (INT0), Local3)
            Store (DerefOf (Local3), Local4)
            If (CondRefOf (\_SB.EXT2, Local5)) { Increment (Local4) }
            Store (Index (PKG0, One), Local5)
            Store (Match (PKG0, MEQ, One, MTR, Zero, Zero), Local6)
            CreateBitField (BUF0, 0x01, CBF0)
            CreateByteField (BUF0, One, CBY0)
            CreateWordField (BUF0, 0x02, CWF0)
            CreateDWordField (BUF0, 0x04, CDF0)
            CreateQWordField (BUF1, Zero, CQF0)
            CreateField (BUF0, 0x08, 0x10, CFL0)
            CopyObject (INT0, Local7)
            If (LAnd (LEqual (Local0, One), LNot (LGreater (Local1, 0x02))))
            {
                Decrement (Local0)
            }
            If (LOr (LLess (Local0, One), LNotEqual (Local1, Zero))) { Noop }
            If (LLessEqual (Local0, One)) { Noop }
            If (LGreaterEqual (Local0, One)) { Noop }
            While (LLess (Local0, 0x10))
            {
                Increment (Local0)
                If (LEqual (Local0, 0x05)) { Continue }
                If (LEqual (Local0, 0x08)) { Break }
            }
            If (Acquire (MTX0, 0xFFFF)) { Release (MTX0) }
            Signal (EVT0)
            Wait (EVT0, 0x0010)
            Reset (EVT0)
            Notify (\_SB.PCI0, 0x80)
            Sleep (0x0A)
            Stall (0x32)
            Store (Timer, Local0)
            Store (Revision, Debug)
            Store (\_SB.EXT1 (One, 0x02), Local1)
            Store (ASL2 (One, 0x02), Local2)
            BreakPoint
            Fatal (0x01, 0x00000002, Local0)
            LoadTable ("OEM1", "", "", "\\", "", Zero)
            Return (Local0)
        }
    }
}
