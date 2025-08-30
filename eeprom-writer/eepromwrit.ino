//#include <24LC256.h>
#include <Wire.h>
#include <extEEPROM.h>
#include "data.h"

// E24LC256 MyEEPROM(0x50);

#define EEPROM_SIZE 0x7FFF
extEEPROM myEEPROM(kbits_256, 1, 64, 0x50);

void setup() {
  // put your setup code here, to run once:
  Serial.begin(9600);
  Serial.println("We here!");

  // Figure out the high addr offset byte that the mcu should use
  Serial.print("The address counter offset in the PIC should be set to: 0x");
  unsigned short mcuOffset = EEPROM_SIZE - sizeof(data) + 0x8000;
  Serial.print(mcuOffset, HEX);
  Serial.println("");

  // Initiate the eeprom eeprom-ing
  byte i2cStat = myEEPROM.begin(myEEPROM.twiClock100kHz);
  delay(500);
  if (i2cStat != 0) {
    Serial.print("I2C problem :( ");
    Serial.println(i2cStat);
    while (true) { }
  }
  Serial.println("EEPROM begun!");

  // Write actual data
  byte buf[256];
  for (unsigned long i = 0; i < sizeof(data); i += 256) {
    Serial.print(i);
    Serial.print("/");
    Serial.println(sizeof(data));
    delay(1000);

    // Copy data over to write buffer, because I can't just pass a pointer to program memory normally so I cheat :)
    for (uint16_t j = 0; j < 256; j++) {
      if (i+j < sizeof(data))
        buf[j] = pgm_read_byte(&data[i+j]);
      else
        buf[j] = 0x00;
    }

    // Do the write
    byte writeStatus = myEEPROM.write(i, buf, 256);
    if (writeStatus != 0) {
      Serial.print("Byte at ");
      Serial.print(i);
      Serial.print(" failed to write :(. Status = ");
      Serial.println(writeStatus);
    }
    delay(5);
  }

  Serial.println("Done writing!");
  while (true) { }
  Serial.println("Beginning verification...");

  for (unsigned long i = 0; i < sizeof(data); i++) {
    if (i % 256 == 0) {
      Serial.print(i);
      Serial.print("/");
      Serial.println(sizeof(data));
      delay(1000);
    }

    uint8_t expected = i < sizeof(data) ? pgm_read_byte(&data[i]) : 0x00;
    uint8_t gotten;

    if (myEEPROM.read(i, &gotten, sizeof(gotten)) != 0 || expected != gotten) {
      Serial.print("Byte at ");
      Serial.print(i);
      Serial.print(" was written incorrectly!: Expected = ");
      Serial.print(expected);
      Serial.print(", Gotten = ");
      Serial.println(gotten);
    }
  }

  Serial.println("Done verification!");
}

  // Write zeroes

  // MyEEPROM.init();

  // switch (MyEEPROM.getStatus()) {
  //   case  MyEEPROM.EEPROM_FOUND:
  //     Serial.println(F("EEPROM found."));
  //     break;

  //   case MyEEPROM.EEPROM_NOT_FOUND:
  //     Serial.println(F("EEPROM not found. Halting operations."));
  //     while (true) {}
  //     break;

  //   default:
  //     Serial.println(F("Unkown status. Halting operations."));
  //     while (true) {}
  //     break;
  // }

  // Serial.println("Beginning EEPROM data write...");
  // write_data();
  // Serial.println("Done writing EEPROM data!");

  // Serial.println("Verifying EEPROM data...");
  // verify_data();
  // Serial.println("EEPROM done verifying!");
//}

// void write_data() {
//   for (uint16_t i = 0; i < EEPROM_SIZE; i++) {
//     //uint8_t data_to_write = i < sizeof(data) ? pgm_read_byte(&data[i]) : 0x00;
//     uint8_t data_to_write = i < sizeof(data) ? pgm_read_byte(&data[i]) : 0x00;
//     MyEEPROM.write(i, data_to_write);
//     delay(1);
//     uint8_t read_byte = MyEEPROM.read(i);

//     if (read_byte != data_to_write) {
//       Serial.print("Byte at ");
//       Serial.print(i);
//       Serial.print(" was written incorrectly!: Expected = ");
//       Serial.print(data_to_write);
//       Serial.print(", Gotten = ");
//       Serial.println(read_byte);
//     }
    
//     if (i % 256 == 0) {
//       Serial.print(i);
//       Serial.print("/");
//       Serial.println(EEPROM_SIZE);
//       delay(1000);
//     }
//   }
// }

// void verify_data() {
//   for (uint16_t i = 0; i < EEPROM_SIZE; i++) {
//     uint8_t original = i < sizeof(data) ? pgm_read_byte(&data[i]) : 0x00;
//     uint8_t gotten = MyEEPROM.read(i);
//     if (original != gotten) {
//       Serial.print("Byte at ");
//       Serial.print(i);
//       Serial.print(" is incorrect!: Original = ");
//       Serial.print(original);
//       Serial.print(", Gotten = ");
//       Serial.println(gotten);
//     }
    
//     if (i % 256 == 0) {
//       Serial.print(i);
//       Serial.print("/");
//       Serial.println(EEPROM_SIZE);
//     }
//   }
// }

void loop() {
  // put your main code here, to run repeatedly:

}
