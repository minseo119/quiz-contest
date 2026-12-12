// 동작의 결과 안내(result). 글은 「막힘」「실패」「제출」「지각」으로 시작한다. [공고 §2.6.6, 설계 5.6]
// 글이 없으면 아무것도 그리지 않는다.
export default function ResultMessage({ message }: { message: string }) {
  if (!message) return null;
  return (
    <p data-testid="result" role="status" className="message">
      {message}
    </p>
  );
}
