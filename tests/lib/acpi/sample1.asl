// sample1.asl - an SSDT for acpi_tools: names, a region and its field, methods, a resource template.
// SPDX-License-Identifier: GPL-3.0-or-later
DefinitionBlock ("", "SSDT", 2, "XSPE", "SAMPLE1", 0x00000001)
{
    External (\_SB.EXTM, MethodObj)
    Scope (\_SB)
    {
        Device (PCI0)
        {
            Name (_HID, EisaId ("PNP0A08"))
            Name (_CID, EisaId ("PNP0A03"))
            Name (_UID, Zero)
            Name (PKG1, Package (0x03) { One, "str", \_SB.PCI0 })
            OperationRegion (PCST, SystemIO, 0xAE00, 0x08)
            Field (PCST, DWordAcc, NoLock, WriteAsZeros)
            {
                PCIU,   32,
                Offset (0x06),
                PCID,   8,
                ,   3,
                BITS,   5
            }
            Method (_STA, 0, NotSerialized)
            {
                Return (0x0F)
            }
            Method (ADD2, 2, Serialized)
            {
                Local0 = (Arg0 + Arg1)
                If ((Local0 > 0x1234))
                {
                    Return (ADD2 (Local0, One))
                }
                Else
                {
                    Store (EXTM (0x05), Local1)
                }
                While (One) { Break }
                Return (Local0)
            }
            Name (_CRS, ResourceTemplate ()
            {
                WordBusNumber (ResourceProducer, MinFixed, MaxFixed, PosDecode, 0x0000, 0x0000, 0x00FF, 0x0000, 0x0100,,, )
                IO (Decode16, 0x0CF8, 0x0CF8, 0x01, 0x08, )
                DWordMemory (ResourceProducer, PosDecode, MinFixed, MaxFixed, Cacheable, ReadWrite, 0x00000000, 0x000A0000, 0x000BFFFF, 0x00000000, 0x00020000,,, , AddressRangeMemory, TypeStatic)
                QWordMemory (ResourceProducer, PosDecode, MinFixed, MaxFixed, Cacheable, ReadWrite, 0x0, 0x8000000000, 0xFFFFFFFFFF, 0x0, 0x8000000000,,, , AddressRangeMemory, TypeStatic)
                IRQNoFlags () {1}
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive, ,, ) {0x10, 0x11}
                Memory32Fixed (ReadOnly, 0xFED00000, 0x00000400, )
            })
            CreateDWordField (_CRS, 0x08, MINV)
            Mutex (MUT0, 0x00)
        }
    }
}
