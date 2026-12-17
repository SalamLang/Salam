#ifndef SALAM_BOARD_ESP32C3_H
#define SALAM_BOARD_ESP32C3_H

#define SALAM_BOARD_HW 1

#ifndef SALAM_RT_UART_CLK_HZ
#  define SALAM_RT_UART_CLK_HZ 80000000u
#endif

#ifndef SALAM_RT_HEAP_SIZE
#  define SALAM_RT_HEAP_SIZE (96u * 1024u)
#endif

#define ESP_REG(addr) (*(volatile uint32_t *)(uintptr_t)(addr))

#define ESP_UART0 0x60000000u
#define ESP_UART_FIFO 0x00u
#define ESP_UART_CLKDIV 0x14u
#define ESP_UART_STATUS 0x1Cu

#define ESP_GPIO 0x60004000u
#define ESP_GPIO_OUT_W1TS 0x08u
#define ESP_GPIO_OUT_W1TC 0x0Cu
#define ESP_GPIO_ENABLE_W1TS 0x24u
#define ESP_GPIO_ENABLE_W1TC 0x28u
#define ESP_GPIO_IN 0x3Cu
#define ESP_GPIO_FUNC_OUT_SEL 0x554u
#define ESP_GPIO_PINS 22

#define ESP_IO_MUX 0x60009000u
#define ESP_IO_MUX_FUN_WPD (1u << 7)
#define ESP_IO_MUX_FUN_WPU (1u << 8)
#define ESP_IO_MUX_FUN_IE (1u << 9)
#define ESP_IO_MUX_MCU_SEL_GPIO (1u << 12)

#define ESP_SYSTIMER 0x60023000u
#define ESP_SYSTIMER_UNIT0_OP 0x04u
#define ESP_SYSTIMER_UNIT0_VALUE_HI 0x40u
#define ESP_SYSTIMER_UNIT0_VALUE_LO 0x44u
#define ESP_SYSTIMER_TICKS_PER_US 16u

#define ESP_RTC_CNTL 0x60008000u
#define ESP_TIMG0 0x6001F000u
#define ESP_TIMG1 0x60020000u

static void esp_disable_watchdogs(void)
{
    ESP_REG(ESP_RTC_CNTL + 0xA8u) = 0x50D83AA1u;
    ESP_REG(ESP_RTC_CNTL + 0x90u) = 0;
    ESP_REG(ESP_RTC_CNTL + 0xA8u) = 0;
    ESP_REG(ESP_RTC_CNTL + 0xB0u) = 0x8F1D312Au;
    ESP_REG(ESP_RTC_CNTL + 0xACu) = 1u << 31;
    ESP_REG(ESP_RTC_CNTL + 0xB0u) = 0;
    ESP_REG(ESP_TIMG0 + 0x64u) = 0x50D83AA1u;
    ESP_REG(ESP_TIMG0 + 0x48u) = 0;
    ESP_REG(ESP_TIMG0 + 0x64u) = 0;
    ESP_REG(ESP_TIMG1 + 0x64u) = 0x50D83AA1u;
    ESP_REG(ESP_TIMG1 + 0x48u) = 0;
    ESP_REG(ESP_TIMG1 + 0x64u) = 0;
}

void salam_rt_board_init(void)
{
    esp_disable_watchdogs();
}

static uint64_t esp_ticks(void)
{
    ESP_REG(ESP_SYSTIMER + ESP_SYSTIMER_UNIT0_OP) = 1u << 30;
    while ((ESP_REG(ESP_SYSTIMER + ESP_SYSTIMER_UNIT0_OP) & (1u << 29)) == 0) {
    }
    uint32_t hi = ESP_REG(ESP_SYSTIMER + ESP_SYSTIMER_UNIT0_VALUE_HI) & 0xFFFFFu;
    uint32_t lo = ESP_REG(ESP_SYSTIMER + ESP_SYSTIMER_UNIT0_VALUE_LO);
    return ((uint64_t)hi << 32) | lo;
}

uint64_t salam_rt_micros(void)
{
    return esp_ticks() / ESP_SYSTIMER_TICKS_PER_US;
}

void salam_rt_gpio_mode(int pin, int mode)
{
    if (pin < 0 || pin >= ESP_GPIO_PINS) {
        return;
    }
    uint32_t mux = ESP_IO_MUX + 4u + 4u * (uint32_t)pin;
    uint32_t v = ESP_IO_MUX_MCU_SEL_GPIO;
    if (mode == 0) {
        v |= ESP_IO_MUX_FUN_IE;
    } else if (mode == 2) {
        v |= ESP_IO_MUX_FUN_IE | ESP_IO_MUX_FUN_WPU;
    } else if (mode == 3) {
        v |= ESP_IO_MUX_FUN_IE | ESP_IO_MUX_FUN_WPD;
    }
    ESP_REG(mux) = v;
    if (mode == 1) {
        ESP_REG(ESP_GPIO + ESP_GPIO_FUNC_OUT_SEL + 4u * (uint32_t)pin) = 0x80u;
        ESP_REG(ESP_GPIO + ESP_GPIO_ENABLE_W1TS) = 1u << pin;
    } else {
        ESP_REG(ESP_GPIO + ESP_GPIO_ENABLE_W1TC) = 1u << pin;
    }
}

void salam_rt_gpio_write(int pin, int level)
{
    if (pin < 0 || pin >= ESP_GPIO_PINS) {
        return;
    }
    ESP_REG(ESP_GPIO + (level ? ESP_GPIO_OUT_W1TS : ESP_GPIO_OUT_W1TC)) = 1u << pin;
}

int salam_rt_gpio_read(int pin)
{
    if (pin < 0 || pin >= ESP_GPIO_PINS) {
        return 0;
    }
    return (int)((ESP_REG(ESP_GPIO + ESP_GPIO_IN) >> pin) & 1u);
}

uint64_t salam_rt_pulse_in(int pin, int level, uint64_t timeout_us)
{
    uint64_t start = salam_rt_micros();
    while (salam_rt_gpio_read(pin) == level) {
        if (salam_rt_micros() - start > timeout_us) {
            return 0;
        }
    }
    while (salam_rt_gpio_read(pin) != level) {
        if (salam_rt_micros() - start > timeout_us) {
            return 0;
        }
    }
    uint64_t rise = salam_rt_micros();
    while (salam_rt_gpio_read(pin) == level) {
        if (salam_rt_micros() - rise > timeout_us) {
            return 0;
        }
    }
    return salam_rt_micros() - rise;
}

void salam_rt_uart_config(int port, int baud)
{
    if (port != 0 || baud <= 0) {
        return;
    }
    uint32_t div16 = (uint32_t)(((uint64_t)SALAM_RT_UART_CLK_HZ * 16u) / (uint32_t)baud);
    uint32_t whole = div16 >> 4;
    uint32_t frac = div16 & 15u;
    ESP_REG(ESP_UART0 + ESP_UART_CLKDIV) = (frac << 20) | (whole & 0xFFFu);
}

void salam_rt_uart_write(int port, int value)
{
    if (port != 0) {
        return;
    }
    while (((ESP_REG(ESP_UART0 + ESP_UART_STATUS) >> 16) & 0x3FFu) >= 126u) {
    }
    ESP_REG(ESP_UART0 + ESP_UART_FIFO) = (uint32_t)(value & 255);
}

int salam_rt_uart_peek(int port)
{
    if (port != 0) {
        return 0;
    }
    return (ESP_REG(ESP_UART0 + ESP_UART_STATUS) & 0x3FFu) != 0;
}

int salam_rt_uart_read(int port)
{
    if (!salam_rt_uart_peek(port)) {
        return -1;
    }
    return (int)(ESP_REG(ESP_UART0 + ESP_UART_FIFO) & 255u);
}

#endif
