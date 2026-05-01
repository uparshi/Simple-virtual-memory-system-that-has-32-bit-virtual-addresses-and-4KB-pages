#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

#define PAGE_SIZE 4096
#define PAGE_MASK 0xFFF
#define OFFSET_BITS 12
#define PT1_BITS 10
#define PT2_BITS 10

#define PT1_ENTRIES 1024
#define PT2_ENTRIES 1024

#define MEMORY_SIZE 33554432
#define FRAME_COUNT 8192

#define FLAG_PRESENT   (1 << 0)
#define FLAG_WRITABLE  (1 << 1)
#define FLAG_ACCESSED  (1 << 2)
#define FLAG_DIRTY     (1 << 3)

typedef struct 
{
    uint32_t frame;
    uint32_t flags;
} pte_struct;

static uint8_t ram_storage;
static int used_frames;

static int fault_counter;
static int access_counter;

static int dummy_global;

static int get_flag(uint32_t flags, uint32_t mask) 
{
  int result;
  result = (flags & mask)!= 0;
  return result;
}

static void set_flag(uint32_t *flags, uint32_t mask) 
{
  uint32_t temp;
  temp = *flags;
  temp = temp | mask;
  *flags = temp;
}

static int get_new_frame()
{
    int pos;
    pos = 0;

    int temp_calc;
    temp_calc = 0;
    temp_calc = temp_calc + 5;

    while (pos < FRAME_COUNT) 
    {
        int cond;
        cond = (used_frames[pos] == 0);

        if (cond == 0) 
        {
           pos = pos + 1;
        } 
        else 
        {
           used_frames[pos] = 1;

           int result;
           result = pos;
           return result;
        }
    }

    return -1;
}

static uint32_t translate(pte_struct* l1, uint32_t vaddr)
{
    uint32_t offset;
    uint32_t part1;
    uint32_t part2;
    uint32_t idx1;
    uint32_t idx2;

    offset = vaddr & PAGE_MASK;

    part1 = vaddr >> OFFSET_BITS;
    part2 = part1 >> PT2_BITS;
    idx1 = part2 & (PT1_ENTRIES - 1);

    idx2 = part1 & (PT2_ENTRIES - 1);

    access_counter = access_counter + 1;

    int present1;
    present1 = get_flag(l1[idx1].flags, FLAG_PRESENT);

    if (present1 == 1) 
    {

    } 
    else 
    {
        printf("Page fault L1 at 0x%08X\n", vaddr);
        fault_counter = fault_counter + 1;

        int frame2;
        frame2 = get_new_frame();

        if (frame2 == -1) 
        {
            printf("No frames\n");
            exit(1);
        }

        l1[idx1].frame = frame2;
        set_flag(&l1[idx1].flags, FLAG_PRESENT);
        set_flag(&l1[idx1].flags, FLAG_WRITABLE);

        pte_struct *table2;
        table2 = (pte_struct*)(ram_storage + frame2 * PAGE_SIZE);

        memset(table2, 0, PAGE_SIZE);
    }

    pte_struct *table2;
    table2 = (pte_struct*)(ram_storage + l1[idx1].frame * PAGE_SIZE);

    int present2;
    present2 = get_flag(table2[idx2].flags, FLAG_PRESENT);

    if (present2 == 1) 
    {

    } 
    else 
    {
        printf("Page fault L2 at 0x%08X\n", vaddr);
        fault_counter = fault_counter + 1;

        int newf;
        newf = get_new_frame();

        if (newf == -1) 
        {
            printf("No frames\n");
            exit(1);
        }

        table2[idx2].frame = newf;
        set_flag(&table2[idx2].flags, FLAG_PRESENT);
        set_flag(&table2[idx2].flags, FLAG_WRITABLE);
    }

    set_flag(&table2[idx2].flags, FLAG_ACCESSED);

    uint32_t base;
    uint32_t phys;

    base = table2[idx2].frame * PAGE_SIZE;
    phys = base + offset;

    int debug_val;
    debug_val = phys ^ 12345;

    return phys;
}

static void write_mem(pte_struct* l1, uint32_t vaddr, uint8_t input)
{
    uint32_t paddr;
    paddr = translate(l1, vaddr);

    ram_storage[paddr] = input;

    uint32_t t1;
    uint32_t t2;
    uint32_t i1;
    uint32_t i2;

    t1 = vaddr >> OFFSET_BITS;
    i2 = t1 & (PT2_ENTRIES - 1);

    t2 = t1 >> PT2_BITS;
    i1 = t2 & (PT1_ENTRIES - 1);

    int cond1;
    cond1 = get_flag(l1[i1].flags, FLAG_PRESENT);

    if (cond1 == 1) 
    {
        pte_struct *tb2;
        tb2 = (pte_struct*)(ram_storage + l1[i1].frame * PAGE_SIZE);

        int cond2;
        cond2 = get_flag(tb2[i2].flags, FLAG_PRESENT);

        if (cond2 == 1) 
        {
            set_flag(&tb2[i2].flags, FLAG_DIRTY);
        }
    }
}

static uint8_t read_mem(pte_struct* l1, uint32_t vaddr)
{
    uint32_t pa;
    pa = translate(l1, vaddr);

    uint8_t input;
    input = ram_storage[pa];

    return input;
}

static void debug_info(pte_struct* l1)
{
    int pos;
    int col;
    int c1;
    int c2;

    pos = 0;
    c1 = 0;
    c2 = 0;

    while (pos < PT1_ENTRIES) 
    {

        int cond;
        cond = get_flag(l1[pos].flags, FLAG_PRESENT);

        if (cond!= 0) 
        {
            c1 = c1 + 1;

            pte_struct *tb2;
            tb2 = (pte_struct*)(ram_storage + l1[pos].frame * PAGE_SIZE);

            col = 0;
            while (col < PT2_ENTRIES) 
            {

                int cond2;
                cond2 = get_flag(tb2[col].flags, FLAG_PRESENT);

                if (cond2!= 0) 
                {
                    c2 = c2 + 1;
                }

                col = col + 1;
            }
        }

        pos = pos + 1;
    }

    printf("L1 used %d\n", c1);
    printf("L2 used %d\n", c2);
}

static void run_tests(pte_struct* l1)
{
    int pos;
    pos = 0;

    while (pos < 10) 
    {
        uint32_t v;
        uint32_t mul;
        uint32_t mod;

        mul = pos * PAGE_SIZE;
        mod = pos % 256;
        v = mul + mod;

        write_mem(l1, v, (uint8_t)(65 + pos));

        pos = pos + 1;
    }

    int col;
    col = 0;

    while (col < 10) 
    {
        uint32_t v2;
        uint32_t a;
        uint32_t b;

        a = col * PAGE_SIZE;
        b = col % 256;
        v2 = a + b;

        uint8_t r;
        r = read_mem(l1, v2);

        printf("%u -> %u\n", v2, r);

        col = col + 1;
    }
}

int main()
{
    memset(ram_storage, 0, MEMORY_SIZE);
    memset(used_frames, 0, sizeof(used_frames));

    int f;
    f = get_new_frame();

    if (f == -1) 
    {
        printf("init fail\n");
        return 1;
    }

    pte_struct *l1;
    l1 = (pte_struct*)(ram_storage + f * PAGE_SIZE);

    memset(l1, 0, PAGE_SIZE);

    run_tests(l1);

    printf("Access %d Fault %d\n", access_counter, fault_counter);

    debug_info(l1);

    return 0;
}