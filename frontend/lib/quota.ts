import type { Exhibition } from "./types";

/** 模型总数配额：上传模型 + 生成模型（无论是否已关联）不得超过展品总数。 */
export function modelQuota(exhibition: Exhibition): { current: number; total: number } {
  const total = exhibition.exhibits.length;
  const current = exhibition.assets.filter((item) => item.asset_type === "model").length;
  return { current, total };
}

/**
 * 返回空字符串表示可以继续；否则返回给用户看的提示（带“删除多余模型”指引）。
 * replacingAiModel: 同一展品已有 AI 推断模型，生成成功后会替换旧模型（净增 0）。
 */
export function modelQuotaMessage(
  current: number,
  total: number,
  incoming = 1,
  replacingAiModel = false,
): string {
  if (total <= 0) return "展览还没有展品，无法添加模型；请先创建展品。";
  if (current > total) {
    const need = current - total + (replacingAiModel ? 0 : incoming);
    return `模型总数已超过展品总数（当前 ${current}/${total}），请先到「模型库」删除至少 ${Math.max(1, need)} 个多余模型后再继续。`;
  }
  if (replacingAiModel) {
    // 净增 0：满额（current === total）也允许替换本展品旧的 AI 模型。
    return "";
  }
  if (current >= total) {
    return `模型总数已达展品总数（${current}/${total}），请先到「模型库」删除多余模型后再上传/生成新的模型。`;
  }
  if (current + incoming > total) {
    const remaining = total - current;
    return `模型总数不能超过展品总数：展览共 ${total} 件展品，当前已有 ${current} 个模型，本次 ${incoming} 个将超出上限（最多还能添加 ${remaining} 个）。请先到「模型库」删除多余模型后再继续。`;
  }
  return "";
}
