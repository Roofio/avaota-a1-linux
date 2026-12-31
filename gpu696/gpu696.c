// SPDX-License-Identifier: GPL-2.0
// Temporary runtime 696 MHz GPU test. Load and unload with panfrost unbound.
#include <linux/module.h>
#include <linux/clk.h>
#include <linux/clk-provider.h>
#include <linux/of.h>
#include <linux/io.h>
#include <linux/iopoll.h>
#include <linux/delay.h>
#include "ovl.h"

static struct clk *gpu, *pll, *p600;
static void __iomem *ccu;
static unsigned long orig_rate;
static u32 orig_low;
static int ovcs;
static bool hold = true;
module_param(hold, bool, 0444);

static struct clk *get(struct device_node *np, int id)
{
	struct of_phandle_args a = { .np = np, .args_count = 1, .args = { id } };
	return of_clk_get_from_provider(&a);
}

static int set_pll(unsigned long rate, u32 low)
{
	u32 v;
	int ret = clk_set_rate(pll, rate);
	if (ret)
		return ret;
	v = readl(ccu + 0x30);
	writel((v & ~0xffff) | low, ccu + 0x30);
	udelay(20);
	return 0;
}

static int __init g_init(void)
{
	struct device_node *np = of_find_compatible_node(NULL, NULL, "allwinner,sun55i-a523-ccu");
	u32 v;
	int ret;
	if (!np) return -ENODEV;
	gpu = get(np, 51); pll = get(np, 21); p600 = get(np, 5);
	of_node_put(np);
	if (IS_ERR(gpu) || IS_ERR(pll) || IS_ERR(p600)) return -ENODEV;
	ccu = ioremap(0x02001000, 0x1000);
	if (!ccu) return -ENOMEM;
	orig_rate = clk_get_rate(pll);
	orig_low = readl(ccu + 0x30) & 0xffff;
	ret = clk_set_rate(gpu, 600000000);
	if (ret || __clk_get_hw(clk_get_parent(gpu)) == __clk_get_hw(pll)) { ret = ret ?: -EBUSY; goto err; }
	/* 24 MHz * 58 / 2 = 696 MHz, inside the vendor N range 50..105 */
	ret = set_pll(696000000, (57 << 8) | 1);
	if (ret) goto err;
	ret = clk_prepare_enable(pll);
	if (ret) goto restore;
	ret = readl_poll_timeout(ccu + 0x30, v, v & BIT(28), 10, 70000);
	if (ret) { clk_disable_unprepare(pll); goto restore; }
	if (!hold) clk_disable_unprepare(pll);
	ret = of_overlay_fdt_apply(ovl, sizeof(ovl), &ovcs, NULL);
	if (ret) {
		if (ovcs) of_overlay_remove(&ovcs);
		if (hold) clk_disable_unprepare(pll);
		goto restore;
	}
	pr_info("gpu696: pll-gpu=%lu PLL_GPU=%08x hold=%d\n", clk_get_rate(pll), readl(ccu + 0x30), hold);
	return 0;
restore:
	set_pll(orig_rate, orig_low);
err:
	iounmap(ccu);
	clk_put(gpu); clk_put(pll); clk_put(p600);
	return ret;
}

static void __exit g_exit(void)
{
	of_overlay_remove(&ovcs);
	clk_set_rate(gpu, 600000000);
	if (__clk_get_hw(clk_get_parent(gpu)) == __clk_get_hw(pll))
		clk_set_parent(gpu, p600);
	if (hold) clk_disable_unprepare(pll);
	set_pll(orig_rate, orig_low);
	pr_info("gpu696: restored pll-gpu=%lu PLL_GPU=%08x\n", clk_get_rate(pll), readl(ccu + 0x30));
	iounmap(ccu);
	clk_put(gpu); clk_put(pll); clk_put(p600);
}
module_init(g_init);
module_exit(g_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Runtime 696 MHz GPU test");
